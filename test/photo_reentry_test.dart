import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/models/community/community_post_model.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/community/community_post_gallery.dart';
import 'package:fluttertrip/navigation/app_tab_shell.dart';

class Photos extends AddressPhotoPreviewService {
  int calls = 0;
  bool fail = false;
  final pending = <Completer<List<PlacePhoto>>>[];
  bool delayed = false;
  @override
  Future<PlacePhoto?> loadPhoto(String address, String? title) async {
    calls++;
    if (fail) throw StateError('offline');
    return PlacePhoto(reference: 'https://example.invalid/$title', authors: []);
  }

  @override
  Future<List<PlacePhoto>> loadPhotoEntries(String address, String? title) {
    calls++;
    if (fail) return Future.error(StateError('offline'));
    if (delayed) {
      final c = Completer<List<PlacePhoto>>();
      pending.add(c);
      return c.future;
    }
    return Future.value([]);
  }
}

CommunityPost post(String id) => CommunityPost(
    id: id,
    title: id,
    content: '',
    destination: null,
    authorId: 'a',
    authorNickname: 'a',
    createdAt: DateTime(2026),
    placeTitle: id,
    placeAddress: 'Seoul');
void main() {
  testWidgets(
      'Preview retries failures and reloads after disposal, not tab return',
      (tester) async {
    final service = Photos()..fail = true;
    Widget page(bool active) => MaterialApp(
        home: Scaffold(
            body: AppTabVisibility(
                active: active,
                child: SizedBox(
                    height: 150,
                    width: 200,
                    child: AddressPhotoPreview(
                        address: 'Seoul',
                        title: 'Cafe',
                        size: 150,
                        service: service)))));
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(service.calls, 1);
    expect(find.byTooltip('사진 다시 불러오기'), findsOneWidget);
    service.fail = false;
    await tester.tap(find.byTooltip('사진 다시 불러오기'));
    await tester.pumpAndSettle();
    expect(service.calls, 2);
    expect(find.text('Google Maps'), findsOneWidget);
    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(service.calls, 2);
    expect(find.text('Google Maps'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(service.calls, 3);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Gallery ignores old response when the post changes',
      (tester) async {
    final service = Photos()..delayed = true;
    Widget page(String id) => MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 300,
                height: 200,
                child:
                    CommunityPostGallery(post: post(id), service: service))));
    await tester.pumpWidget(page('old'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page('new'));
    await tester.pumpAndSettle();
    expect(service.calls, 2);
    service.pending[1]
        .complete([const PlacePhoto(reference: 'https://example.invalid/new')]);
    await tester.pumpAndSettle();
    service.pending[0].complete([
      const PlacePhoto(reference: 'https://example.invalid/old'),
      const PlacePhoto(reference: 'https://example.invalid/other')
    ]);
    await tester.pumpAndSettle();
    expect(find.text('1/1'), findsOneWidget);
    expect(find.text('1/2'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Gallery retries a failed visible request', (tester) async {
    final service = Photos()..fail = true;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 300,
                height: 200,
                child:
                    CommunityPostGallery(post: post('x'), service: service)))));
    await tester.pumpAndSettle();
    expect(service.calls, 1);
    service.fail = false;
    await tester.tap(find.byTooltip('사진 다시 불러오기'));
    await tester.pumpAndSettle();
    expect(service.calls, 2);
    expect(find.byTooltip('사진 다시 불러오기'), findsNothing);
  });
}
