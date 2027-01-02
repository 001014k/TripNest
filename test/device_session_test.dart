import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/auth/device_session_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? answer;
  late int status;
  late List<Uri> calls;
  late SupabaseClient client;

  setUp(() async {
    answer = 'active';
    status = 200;
    calls = [];
    DeviceSessionService.notice.value = null;
    client = SupabaseClient('https://example.supabase.co', 'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
      calls.add(request.url);
      final path = request.url.path;
      final body = path.endsWith('/token')
          ? {
              'access_token': 'test-token',
              'refresh_token': 'refresh',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': {
                'id': 'me',
                'aud': 'authenticated',
                'app_metadata': {},
                'user_metadata': {},
                'created_at': '2027-01-01T00:00:00Z'
              }
            }
          : path.contains('/rpc/')
              ? answer
              : {};
      return http.Response(
          jsonEncode(body), path.contains('/rpc/') ? status : 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    await client.auth.signInWithPassword(email: 'a@b.test', password: 'x');
  });
  tearDown(() => client.dispose());

  test('서버 답을 그대로 구분하고, 오류는 로그아웃으로 보지 않는다', () async {
    final service = DeviceSessionService(client: client);
    expect(await service.claim(), DeviceSession.active);
    answer = 'took_over';
    expect(await service.claim(), DeviceSession.tookOver);
    answer = 'replaced';
    expect(await service.claim(), DeviceSession.replaced);
    status = 500;
    answer = {'message': 'down'};
    await expectLater(service.claim(), throwsA(isA<PostgrestException>()));
    expect(client.auth.currentSession, isNotNull);
  });

  test('밀려난 기기는 이 기기에서만 로그아웃하고 이유를 남긴다', () async {
    await DeviceSessionService(client: client).leave();
    expect(client.auth.currentSession, isNull);
    expect(
        DeviceSessionService.notice.value, DeviceSessionService.replacedNotice);
    expect(calls.last.path, endsWith('/logout'));
    expect(calls.last.queryParameters['scope'], 'local');
  });
}
