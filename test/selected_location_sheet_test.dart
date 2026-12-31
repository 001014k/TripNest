import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:fluttertrip/widgets/map/selected_location_sheet.dart';

void main() {
  testWidgets('Selected location shows real details and add button works',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var opens = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Align(
                alignment: Alignment.bottomCenter,
                child: SelectedLocationSheet(
                  marker: const Marker(
                      markerId: MarkerId('test'),
                      position: LatLng(37.5, 127),
                      infoWindow: InfoWindow(
                          title: '대림창고', snippet: '서울특별시 성동구 성수동1가 685-700')),
                  metadata: const {
                    'rating': 4.3,
                    'userRatingCount': 1234,
                    'primaryTypeDisplayName': {'text': '복합문화공간'}
                  },
                  fetch: (_) async => null,
                  onAdd: () => opens++,
                )))));
    await tester.pumpAndSettle();
    expect(find.textContaining('4.3 (1,234)'), findsOneWidget);
    expect(find.textContaining('복합문화공간'), findsOneWidget);
    expect(find.text('대림창고'), findsOneWidget);
    expect(find.text('서울특별시 성동구 성수동1가 685-700'), findsOneWidget);
    await tester.tap(find.text('이 장소로 추가하기'));
    expect(opens, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sheet always shows whether the place is saved', (tester) async {
    Future<void> show({bool? isSaved, bool checking = false}) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SelectedLocationSheet(
        marker: const Marker(
            markerId: MarkerId('test'),
            position: LatLng(37.5, 127),
            infoWindow: InfoWindow(title: '대림창고', snippet: '서울 성동구')),
        fetch: (_) async => null,
        isSaved: isSaved,
        checkingSaved: checking,
        onAdd: () {},
      ))));
      await tester.pumpAndSettle();
    }

    await show(checking: true);
    expect(find.text('저장 여부 확인 중'), findsOneWidget);
    await show(isSaved: false);
    expect(find.text('아직 저장하지 않았어요'), findsOneWidget);
    await show(isSaved: true);
    expect(find.text('내가 저장한 장소'), findsOneWidget);
    expect(find.text('아직 저장하지 않았어요'), findsNothing);
  });
}
