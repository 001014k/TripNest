import 'package:fluttertrip/widgets/community/community_post_gallery.dart';
import 'package:fluttertrip/models/community/community_post_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/places/no_store_image.dart';

class Photos extends AddressPhotoPreviewService {
  int calls = 0;
  @override
  Future<List<PlacePhoto>> loadPhotoEntries(
      String address, String? title) async {
    calls++;
    return [
      const PlacePhoto(
          reference: 'https://example.invalid/photo', isGoogle: false)
    ];
  }

  @override
  Future<PlacePhoto?> loadPhoto(String address, String? title) async {
    calls++;
    return const PlacePhoto(reference: 'https://example.invalid/photo');
  }
}

void main() {
  for (final mode in ['horizontal', 'grid', 'gallery']) {
    testWidgets('$mode preserves loaded photo after leaving viewport',
        (tester) async {
      final service = Photos(), scroll = ScrollController();
      addTearDown(scroll.dispose);
      Widget item(int i) => i != 0
          ? const SizedBox(width: 240, height: 200)
          : mode == 'gallery'
              ? CommunityPostGallery(
                  service: service,
                  post: CommunityPost(
                      id: 'p',
                      title: 'p',
                      content: '',
                      destination: null,
                      authorId: 'u',
                      authorNickname: 'u',
                      createdAt: DateTime(2026),
                      placeTitle: 'Cafe',
                      placeAddress: 'Seoul'))
              : AddressPhotoPreview(
                  address: 'Seoul', title: 'Cafe', size: 200, service: service);
      final list = mode == 'grid'
          ? GridView.builder(
              controller: scroll,
              itemCount: 40,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, mainAxisExtent: 200),
              itemBuilder: (_, i) => item(i))
          : ListView.builder(
              controller: scroll,
              scrollDirection:
                  mode == 'horizontal' ? Axis.horizontal : Axis.vertical,
              itemExtent: 240,
              itemCount: 40,
              itemBuilder: (_, i) => item(i));
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: SizedBox(height: 400, child: list))));
      await tester.pumpAndSettle();
      final initial = tester.state(find.byType(NoStoreImage));
      for (var i = 0; i < 3; i++) {
        scroll.jumpTo(3000);
        await tester.pumpAndSettle();
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        expect(identical(tester.state(find.byType(NoStoreImage)), initial),
            isTrue);
      }
      expect(service.calls, 1);
      await tester.pumpWidget(const SizedBox());
      expect(initial.mounted, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
      'Loaded list card retains image state across repeated offscreen scrolls',
      (tester) async {
    final service = Photos(), scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget page() => MaterialApp(
        home: Scaffold(
            body: ListView.builder(
                controller: scroll,
                itemCount: 30,
                itemExtent: 200,
                itemBuilder: (_, i) => i == 0
                    ? AddressPhotoPreview(
                        address: 'Seoul',
                        title: 'Cafe',
                        size: 200,
                        service: service)
                    : const SizedBox(height: 200))));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    final imageState = tester.state(find.byType(NoStoreImage));
    for (var i = 0; i < 3; i++) {
      scroll.jumpTo(3000);
      await tester.pumpAndSettle();
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(identical(tester.state(find.byType(NoStoreImage)), imageState),
          isTrue);
    }
    expect(service.calls, 1);
    await tester.pumpWidget(const SizedBox());
    expect(imageState.mounted, isFalse);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(service.calls, 2);
    expect(tester.takeException(), isNull);
  });
}
