import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/services/map/map_search_service.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_detail_viewmodel.dart';

SharedLinkModel place(int i) => SharedLinkModel(
    id: '$i',
    userId: 'u',
    url: 'https://example.com',
    platform: 'test',
    createdAt: DateTime(2026),
    placeTitle: 'Cafe$i',
    placeAddress: 'Seoul');
void main() {
  test('Map result ID prevents another text search for selected photo',
      () async {
    var searches = 0, details = 0;
    final client = MockClient((r) async {
      if (r.method == 'POST') {
        searches++;
        return http.Response(
            jsonEncode({
              'places': [
                {
                  'id': 'google-id',
                  'displayName': {'text': 'Cafe'},
                  'formattedAddress': 'Seoul',
                  'location': {'latitude': 37, 'longitude': 127}
                }
              ]
            }),
            200);
      }
      details++;
      expect(r.url.path, '/v1/places/google-id');
      return http.Response('{"id":"google-id","photos":[]}', 200);
    });
    final repo = PlaceLookupRepository(client: client);
    await MapSearchService(client: client, repository: repo)
        .search('Cafe', 37, 127);
    await repo.lookup('Cafe, Seoul', PlaceLookupRepository.photoFields);
    expect(searches, 1);
    expect(details, 1);
  });
  test(
      'Known ID link preview supplies photo and rating from one details request',
      () async {
    var calls = 0;
    final repo = PlaceLookupRepository(client: MockClient((r) async {
      calls++;
      expect(r.method, 'GET');
      expect(
          r.url.queryParameters['fields'], 'id,photos,rating,userRatingCount');
      return http.Response(
          '{"id":"p","rating":4.5,"userRatingCount":12,"photos":[{"name":"places/p/photos/one","authorAttributions":[{"displayName":"Author"}]}]}',
          200);
    }));
    await repo.rememberId('Cafe0 Seoul', 'p');
    final vm = SharedLinkDetailViewModel(place(0),
        ratingLoader: (q) =>
            repo.lookup(q, 'id,photos,rating,userRatingCount'));
    addTearDown(vm.dispose);
    expect(calls, 0);
    vm.requestRating(place(0));
    vm.requestRating(place(0));
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1);
    expect(vm.ratingFor(place(0))?.score, 4.5);
    expect(vm.photoFor(place(0))?.authors.first.name, 'Author');
    vm.requestRating(place(0));
    expect(calls, 1);
  });
  test('Offscreen queued card is skipped and can request when visible again',
      () async {
    final pending = <Completer<Map<String, dynamic>?>>[];
    final vm = SharedLinkDetailViewModel(place(0), ratingLoader: (_) {
      final result = Completer<Map<String, dynamic>?>();
      pending.add(result);
      return result.future;
    });
    addTearDown(vm.dispose);
    for (var i = 0; i < 3; i++) {
      vm.requestRating(place(i));
    }
    expect(pending.length, 2);
    vm.cancelQueuedPreview(place(2));
    pending[0].complete({});
    pending[1].complete({});
    await Future<void>.delayed(Duration.zero);
    expect(pending.length, 2);
    vm.requestRating(place(2));
    expect(pending.length, 3);
    pending[2].complete({});
    await Future<void>.delayed(Duration.zero);
  });
}
