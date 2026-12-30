import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/navigation/app_tab_shell.dart';
import 'package:fluttertrip/views/schedule/schedule_view.dart';
import 'package:fluttertrip/widgets/schedule/schedule_browser.dart';

int _queries = 0;

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://example.supabase.co',
        publishableKey: 'test-key',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/schedules')) _queries++;
          return http.Response('[]', 200,
              request: request, headers: {'content-type': 'application/json'});
        }),
        authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false, detectSessionInUri: false));
  });
  tearDownAll(() => Supabase.instance.dispose());

  testWidgets('일정 탭을 처음 열어도 그리는 중에 다시 그리기를 요청하지 않는다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ScheduleView()));
    expect(tester.takeException(), isNull);
    expect(tester.widget<ScheduleBrowser>(find.byType(ScheduleBrowser)).loading,
        isTrue);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    final browser =
        tester.widget<ScheduleBrowser>(find.byType(ScheduleBrowser));
    expect(browser.loading, isFalse);
    expect(browser.hasError, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('다른 탭에 갔다가 돌아오면 오류 없이 한 번만 다시 불러온다', (tester) async {
    _queries = 0;
    const page = ScheduleView();
    Widget tab(bool active) =>
        MaterialApp(home: AppTabVisibility(active: active, child: page));
    Future<void> settle() async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.pumpWidget(tab(true));
    await settle();
    expect(_queries, 1);
    await tester.pumpWidget(tab(false));
    await settle();
    expect(_queries, 1);
    await tester.pumpWidget(tab(true));
    expect(tester.takeException(), isNull);
    await settle();
    expect(tester.takeException(), isNull);
    expect(_queries, 2);
    await tester.pumpWidget(const SizedBox());
  });
}
