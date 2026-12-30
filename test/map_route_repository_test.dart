import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/map/map_route_repository.dart';

void main() {
  test('Rejected reorder is propagated without any individual write fallback',
      () async {
    var writes = 0;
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
      writes++;
      expect(request.url.path, '/rest/v1/rpc/reorder_list_markers_atomic');
      expect(jsonDecode(request.body)['p_marker_ids'], ['b', 'a']);
      return http.Response('{"code":"42501","message":"denied"}', 403,
          request: request, headers: {'content-type': 'application/json'});
    }));
    addTearDown(client.dispose);
    await client.auth
        .signInWithPassword(email: 'test@example.com', password: 'test');
    final markers =
        ['b', 'a'].map((id) => Marker(markerId: MarkerId(id))).toList();
    final repository = MapRouteRepository(client, markers, {});
    markers.clear(); // 저장소는 의도한 순서를 미리 복사해 둡니다.
    await expectLater(repository.updateMarkerOrdersForList('list'),
        throwsA(isA<PostgrestException>()));
    expect(writes, 1);
  });
}
