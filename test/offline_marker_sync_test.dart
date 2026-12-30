import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';
import 'package:fluttertrip/services/infrastructure/database_helper.dart';

class Queue extends Fake implements DatabaseHelper {
  final String owner;
  Queue(this.owner);
  final completed = <String>[];
  @override
  Future<List<Map<String, dynamic>>> getUnsyncedMarkers(String userId) async {
    expect(userId, owner);
    return ['fail', 'success']
        .map((id) => <String, dynamic>{
              'id': id,
              'title': id,
              'latitude': 37,
              'longitude': 127,
              'description': ''
            })
        .toList();
  }

  @override
  Future<void> updateMarkerSyncStatus(String id, String userId) async {
    expect(userId, owner);
    completed.add(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Failure stays queued; subsequent marker syncs through atomic RPC',
      () async {
    const uid = '00000000-0000-0000-0000-000000000001';
    final requests = <String>[];
    final client = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
      if (request.url.path.contains('/token')) {
        return http.Response(
            jsonEncode({
              'access_token': 'test',
              'refresh_token': 'test',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': {
                'id': uid,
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
      final id = jsonDecode(request.body)['p_id'] as String;
      requests.add(id);
      return http.Response(
          id == 'fail' ? '{"code":"42501","message":"denied"}' : '"success"',
          id == 'fail' ? 403 : 200,
          request: request,
          headers: {'content-type': 'application/json'});
    }));
    addTearDown(client.dispose);
    await client.auth
        .signInWithPassword(email: 'test@example.com', password: 'test');
    final queue = Queue(uid);
    await MarkerService(client: client, database: queue).syncOfflineMarkers();
    expect(requests, ['fail', 'success']);
    expect(queue.completed, ['success']);
  });
}
