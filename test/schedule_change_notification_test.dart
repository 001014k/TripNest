import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/schedule/schedule_service.dart';
import 'package:fluttertrip/models/schedule/schedule_model.dart';

void main() {
  test(
      'Separate service instances notify shared listeners only after successful writes',
      () async {
    var fail = false;
    final client = SupabaseClient('https://example.supabase.co', 'test-key',
        httpClient: MockClient((request) async => fail
            ? http.Response('{"message":"denied","code":"42501"}', 403,
                headers: {'content-type': 'application/json'}, request: request)
            : http.Response('[{"id":"test"}]', 200,
                headers: {'content-type': 'application/json'},
                request: request)));
    final editor = ScheduleService(client: client);
    final listEditor = ScheduleService(client: client);
    var changes = 0;
    void onChanged() => changes++;
    ScheduleService.changes.addListener(onChanged);
    addTearDown(() async {
      ScheduleService.changes.removeListener(onChanged);
      await client.dispose();
    });
    final schedule = ScheduleModel(
        id: 'test',
        userId: 'owner',
        title: '여행',
        startTime: DateTime(2026, 10, 13, 11),
        endTime: DateTime(2026, 10, 13, 12),
        colorValue: 0xFF222222);
    final save = editor.addOrUpdate(schedule);
    expect(changes, 0);
    await save;
    expect(changes, 1);
    await listEditor.addAll([schedule]);
    expect(changes, 2);
    await listEditor.addAll([]);
    expect(changes, 2);
    await editor.delete('test');
    expect(changes, 3);
    fail = true;
    await expectLater(
        editor.addOrUpdate(schedule), throwsA(isA<PostgrestException>()));
    await expectLater(
        listEditor.addAll([schedule]), throwsA(isA<PostgrestException>()));
    await expectLater(
        editor.delete('test'), throwsA(isA<PostgrestException>()));
    expect(changes, 3);
  });
  test('Time update retains metadata and checks original revision', () async {
    var conflict = false;
    var requests = 0;
    final client = SupabaseClient('https://example.supabase.co', 'test-key',
        httpClient: MockClient((request) async {
      requests++;
      expect(request.method, 'PATCH');
      expect(request.url.queryParameters['revision'], 'eq.7');
      expect(request.url.queryParameters['user_id'], 'eq.owner');
      expect(request.url.queryParameters['id'], 'eq.event');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['place_id'], 'place');
      expect(body['collaborator_ids'], ['friend']);
      expect(DateTime.parse(body['start_time']).toLocal(),
          DateTime(2026, 12, 11, 12));
      return http.Response(conflict ? '[]' : '[{"id":"event"}]', 200,
          headers: {'content-type': 'application/json'}, request: request);
    }));
    addTearDown(client.dispose);
    final service = ScheduleService(client: client);
    final original = ScheduleModel(
        id: 'event',
        userId: 'owner',
        title: '여행',
        revision: 7,
        startTime: DateTime(2026, 12, 11, 10),
        endTime: DateTime(2026, 12, 11, 11),
        colorValue: 0xFF222222,
        placeId: 'place',
        collaboratorIds: ['friend']);
    final updated = scheduleWithTimes(
        original, DateTime(2026, 12, 11, 12), DateTime(2026, 12, 11, 13));
    await service.addOrUpdate(updated, expectedRevision: original.revision);
    conflict = true;
    await expectLater(
        service.addOrUpdate(updated, expectedRevision: original.revision),
        throwsA(isA<ScheduleConflict>()));
    expect(requests, 2);
  });
}
