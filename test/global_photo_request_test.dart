import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/services/places/places_service.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';

void main() {
  testWidgets('Common photo previews skip offscreen cards and empty list cover',
      (tester) async {
    var calls = 0;
    final service = AddressPhotoPreviewService(client: MockClient((_) async {
      calls++;
      return http.Response('{"places":[]}', 200);
    }));
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                controller: scroll,
                child: Column(children: [
                  AddressPhotoPreview(
                      address: '', title: '', size: 100, service: service),
                  const SizedBox(height: 900),
                  AddressPhotoPreview(
                      address: 'Seoul',
                      title: 'Cafe',
                      size: 150,
                      service: service),
                ])))));
    await tester.pumpAndSettle();
    expect(calls, 0);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pumpAndSettle();
    expect(calls, 1);
  });
  test('AI fallback search ID avoids another photo text search', () async {
    var searches = 0, details = 0;
    final client = MockClient((r) async {
      if (r.method == 'POST') {
        searches++;
        return http.Response(
            '{"places":[{"id":"p","displayName":{"text":"Cafe"},"formattedAddress":"Seoul"}]}',
            200);
      }
      details++;
      return http.Response('{"id":"p","photos":[]}', 200);
    });
    final repo = PlaceLookupRepository(client: client);
    await PlacesService(client: client, repository: repo)
        .searchPlacesByKeyword('Cafe Seoul');
    await repo.lookup('Cafe, Seoul', PlaceLookupRepository.photoFields);
    expect(searches, 1);
    expect(details, 1);
  });
}
