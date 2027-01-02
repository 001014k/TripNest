import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/auth/legal_document.dart';
import 'package:fluttertrip/services/auth/auth_service.dart';
import 'package:fluttertrip/services/auth/consent_service.dart';
import 'package:fluttertrip/views/auth/terms_agreement_view.dart';
import 'package:fluttertrip/widgets/auth/legal_document_sheet.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

List<Map<String, dynamic>> _rows(
        {String? oldDocument, LegalDocument? withdrawn}) =>
    [
      for (final document in LegalDocument.values)
        {
          'document': document.name,
          'version': document.name == oldDocument ? 'old' : document.version,
          'agreed': document.required,
        },
      if (withdrawn != null)
        {
          'document': withdrawn.name,
          'version': withdrawn.version,
          'agreed': false
        },
    ];

void main() {
  late String? nickname;
  late List<Map<String, dynamic>> consents;
  late int status;
  late List<http.Request> consentCalls;
  late SupabaseClient client;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nickname = '여행자';
    consents = _rows();
    status = 200;
    consentCalls = [];
    client = SupabaseClient('https://example.supabase.co', 'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
      const headers = {'content-type': 'application/json; charset=utf-8'};
      if (request.url.path.endsWith('/profiles')) {
        return http.Response(
            jsonEncode([
              {'nickname': nickname}
            ]),
            200,
            request: request,
            headers: headers);
      }
      consentCalls.add(request);
      return http.Response(
          status == 200 ? jsonEncode(consents) : '{"message":"down"}', status,
          request: request, headers: headers);
    }));
  });
  tearDown(() => client.dispose());
  Future<String> route() => AuthService(client: client).entryRoute('me');

  test('동의 → 닉네임 → 홈 순서로 보낸다', () async {
    consents = [];
    nickname = null;
    expect(await route(), '/terms_agreement');
    consents = _rows();
    expect(await route(), '/nickname_setup');
    nickname = '여행자';
    expect(await route(), '/home');
  });

  test('쓰던 사람도 필수 약관이 바뀌거나 철회했으면 다시 묻는다', () async {
    consents = _rows(oldDocument: 'terms');
    expect(await route(), '/terms_agreement');
    consents = _rows(withdrawn: LegalDocument.privacy);
    expect(await route(), '/terms_agreement');
    // 선택 항목은 바뀌거나 동의하지 않아도 막지 않습니다.
    consents = _rows(oldDocument: 'location');
    expect(await route(), '/home');
  });

  test('기록을 못 읽으면 쓰던 사람은 들여보내고 처음 온 사람은 약관부터 보여 준다', () async {
    status = 500;
    expect(await route(), '/home');
    nickname = null;
    expect(await route(), '/terms_agreement');
  });

  test('확인한 기기는 서버에 다시 묻지 않지만 다른 계정은 새로 확인한다', () async {
    final service = ConsentService(client: client);
    expect(await service.isNeeded('me'), isFalse);
    expect(await service.isNeeded('me'), isFalse);
    expect(consentCalls, hasLength(1));
    consents = [];
    expect(await service.isNeeded('other'), isTrue);
  });

  test('선택하지 않은 항목까지 한 번에 기록하고, 필수가 빠지면 보내지 않는다', () async {
    final service = ConsentService(client: client);
    await expectLater(
        service.save('me', {LegalDocument.terms}), throwsArgumentError);
    expect(consentCalls, isEmpty);
    await service.save(
        'me', LegalDocument.values.where((d) => d.required).toSet());
    final sent = jsonDecode(consentCalls.single.body) as List;
    expect({for (final row in sent) row['document']: row['agreed']},
        {'age': true, 'terms': true, 'privacy': true, 'location': false});
    expect(sent.every((row) => !(row as Map).containsKey('user_id')), isTrue);
  });

  testWidgets('모든 약관을 앱 안에서 읽을 수 있고 표 기호가 보이지 않는다', (tester) async {
    for (final file in [
      privacyPolicyFile,
      for (final document in LegalDocument.values)
        if (document.file case final file?) file
    ]) {
      final text = (await tester
          .runAsync(() => rootBundle.loadString('assets/legal/$file.md')))!;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: Column(children: legalDocumentBlocks(text))))));
      expect(tester.takeException(), isNull, reason: file);
      expect(find.textContaining('hm4854@gmail.com'),
          file == 'privacy_consent' ? findsNothing : findsWidgets);
      expect(find.textContaining(RegExp(r'^(\||#)|---')), findsNothing,
          reason: file);
    }
    expect(find.textContaining('만 14세'), findsNothing);
  });

  testWidgets('필수를 모두 고르면 선택 없이도 계속하고, 저장에 실패하면 머문다', (tester) async {
    final saved = <Set<LegalDocument>>[];
    var fail = true, left = 0;
    await tester.pumpWidget(MaterialApp(
        routes: {'/nickname_setup': (_) => const Scaffold(body: Text('닉네임'))},
        home: TermsAgreementPage(
            userId: 'me',
            save: (agreed) async {
              if (fail) throw Exception('offline');
              saved.add(agreed);
            },
            nextRoute: () async => '/nickname_setup',
            leave: () async => ++left > 0)));
    final next = find.text('동의하고 계속하기');
    await tester.tap(next);
    await tester.pump();
    expect(saved, isEmpty);
    for (final document in LegalDocument.values.where((d) => d.required)) {
      await tester.tap(find.text('[필수] ${document.title}', findRichText: true));
      await tester.pump();
    }
    await tester.tap(next);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('동의 내용을 저장하지 못했어요'), findsOneWidget);
    await tester.tap(find.text('동의하지 않고 로그아웃'));
    expect(left, 1);
    await tester.pumpWidget(const SizedBox());

    fail = false;
    await tester.pumpWidget(MaterialApp(
        routes: {'/nickname_setup': (_) => const Scaffold(body: Text('닉네임'))},
        home: TermsAgreementPage(
            userId: 'me',
            save: (agreed) async => saved.add(agreed),
            nextRoute: () async => '/nickname_setup')));
    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(saved.single, LegalDocument.values.toSet());
    expect(find.text('닉네임'), findsOneWidget);
  });
}
