import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final fails in [false, true]) {
    test('Atomic RPC failure=$fails: only committed save sends notification',
        () async {
      final paths = <String>[];
      final client = SupabaseClient('https://example.supabase.co', 'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          httpClient: MockClient((request) async {
        paths.add(request.url.path);
        if (request.url.path.contains('/token')) {
          return http.Response(
              jsonEncode({
                'access_token': 'test-token',
                'refresh_token': 'test-refresh',
                'token_type': 'bearer',
                'expires_in': 3600,
                'user': {
                  'id': '00000000-0000-0000-0000-000000000001',
                  'app_metadata': {},
                  'user_metadata': {},
                  'aud': 'authenticated',
                  'created_at': '2026-01-01T00:00:00Z'
                }
              }),
              200,
              headers: {'content-type': 'application/json'});
        }
        expect(request.url.path, '/rest/v1/rpc/create_user_marker_atomic');
        expect(jsonDecode(request.body)['p_list_id'], 'list');
        return fails
            ? http.Response('{"code":"42501","message":"denied"}', 403,
                request: request, headers: {'content-type': 'application/json'})
            : http.Response('"marker"', 200,
                request: request,
                headers: {'content-type': 'application/json'});
      }));
      addTearDown(client.dispose);
      await client.auth
          .signInWithPassword(email: 'test@example.com', password: 'test');
      var notified = 0;
      final service = MarkerService(
          client: client,
          notifyAdded: (_, __, ___) async {
            notified++;
            throw StateError('notification offline');
          });
      final save = service.createUserMarker(
          id: 'marker',
          title: 'place',
          snippet: '',
          latitude: 37,
          longitude: 127,
          keyword: 'cafe',
          imagePath: '',
          address: 'address',
          listId: 'list');
      if (fails) {
        await expectLater(save, throwsA(isA<PostgrestException>()));
      } else {
        expect(await save, isTrue);
      }
      expect(notified, fails ? 0 : 1);
      expect(paths.where((p) => p.startsWith('/rest')), hasLength(1));
    });
  }
}
