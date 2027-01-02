import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/auth/consent_service.dart';
import 'package:fluttertrip/widgets/community/report_sheet.dart';
import 'package:fluttertrip/widgets/planner/ai_consent_sheet.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 실제 서비스에 가짜 서버를 붙여 기록과 확인을 함께 시험합니다.
class _Server {
  final rows = <Map<String, dynamic>>[];
  bool failRead = false, failWrite = false;
  int reads = 0;
  late final client = SupabaseClient('https://example.supabase.co', 'test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
    final write = request.method == 'POST';
    if (!write) reads++;
    final fail = write ? failWrite : failRead;
    if (write && !fail) {
      rows.add(Map<String, dynamic>.from(jsonDecode(request.body)));
    }
    return http.Response(
        fail ? '{"message":"down"}' : jsonEncode(rows), fail ? 400 : 200,
        request: request, headers: {'content-type': 'application/json'});
  }));
  late final service = ConsentService(client: client);
}

void main() {
  // 확인한 계정은 앱을 켠 동안 기억하므로 시험마다 다른 계정을 씁니다.
  var user = 0;
  late String me;
  late _Server server;
  setUp(() {
    me = 'user-${++user}';
    // 연결은 시험 시간이 멈춘 화면 시험 밖에서 만들어야 정상으로 닫힙니다.
    server = _Server()..service;
  });
  tearDown(() => server.client.dispose());

  Future<BuildContext> open(WidgetTester tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: Text('화면'))));
    return tester.element(find.text('화면'));
  }

  Future<bool?> ask(WidgetTester tester, String? button) async {
    final context = await open(tester);
    bool? result;
    ensureAiConsent(context, service: server.service, userId: me)
        .then((value) => result = value);
    await tester.pumpAndSettle();
    if (button != null) {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }
    return result;
  }

  testWidgets('처음에는 보내는 정보를 알리고, 동의하면 다시 묻지 않는다', (tester) async {
    expect(await ask(tester, null), isNull);
    expect(find.textContaining('Google의 AI 서비스 Gemini'), findsOneWidget);
    expect(find.textContaining('약 1km'), findsOneWidget);
    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();
    expect(server.rows.single, {
      'document': 'ai',
      'version': ConsentService.aiVersion,
      'agreed': true
    });
    final reads = server.reads;
    expect(await ask(tester, null), isTrue);
    expect(server.reads, reads);
  });

  testWidgets('동의하지 않거나 창을 닫으면 쓸 수 없고 다음에 다시 묻는다', (tester) async {
    expect(await ask(tester, '동의하지 않기'), isFalse);
    expect(server.rows, isEmpty);
    expect(await ask(tester, null), isNull);
    expect(find.byType(AiConsentSheet), findsOneWidget);
  });

  testWidgets('이전 버전에만 동의했거나 저장에 실패하면 AI를 쓸 수 없다', (tester) async {
    server.rows.add({'document': 'ai', 'version': 'old', 'agreed': true});
    server.failWrite = true;
    expect(await ask(tester, '동의하고 시작하기'), isFalse);
    expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
  });

  testWidgets('기록을 읽지 못하면 동의한 것으로 보지 않는다', (tester) async {
    server.failRead = true;
    expect(await ask(tester, null), isNull);
    expect(find.byType(AiConsentSheet), findsOneWidget);
  });

  testWidgets('MY에서 동의를 거두면 다음에 다시 묻는다', (tester) async {
    await ask(tester, '동의하고 시작하기');
    final context = await open(tester);
    manageAiConsent(context, service: server.service, userId: me);
    await tester.pumpAndSettle();
    await tester.tap(find.text('동의 거두기'));
    await tester.pumpAndSettle();
    expect(server.rows.last['agreed'], isFalse);
    expect(await ask(tester, null), isNull);
    expect(find.text('동의하고 시작하기'), findsOneWidget);
  });

  testWidgets('질문을 쓰다가 열리면 키보드를 닫는다', (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TextField(autofocus: true))));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    ensureAiConsent(tester.element(find.byType(TextField)),
        service: server.service, userId: me);
    await tester.pumpAndSettle();
    expect(find.byType(AiConsentSheet), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('작은 화면, 큰 글자, 키보드가 열린 상태에서도 창이 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await ask(tester, null);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('동의하지 않기'));
    await tester.pumpAndSettle();
    final context = await open(tester);
    showReportSheet(context, target: '글', nickname: '여행자');
    await tester.pumpAndSettle();
    final before = tester.getSize(find.byType(ReportSheet)).height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // 키보드 높이만큼 한 번만 줄어야 합니다.
    expect(before - tester.getSize(find.byType(ReportSheet)).height,
        lessThanOrEqualTo(200));
  });
}
