import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/markers/marker_model.dart';
import 'package:fluttertrip/viewmodels/home/home_viewmodel.dart';
import 'package:fluttertrip/views/home/home_view.dart';
import 'package:provider/provider.dart';

MarkerModel _place(String id) => MarkerModel(
    id: id,
    title: '장소 $id',
    keyword: '카페',
    address: '서울 $id',
    lat: 37,
    lng: 127,
    markerImagePath: '');

void main() {
  testWidgets('새 장소가 앞에 추가되거나 순서가 바뀌어도 기존 사진이 유지된다', (tester) async {
    final vm =
        HomeDashboardViewModel(owner: () => 'a', markerLoader: () async => []);
    addTearDown(vm.dispose);
    Future<void> show(List<String> ids) async {
      await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(390, 844),
          child: ChangeNotifierProvider.value(
              value: vm,
              child: MaterialApp(
                  home: Scaffold(
                      body: RecentMarkersSection(
                          markers: ids.map(_place).toList(),
                          onViewAll: () {}))))));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
    }

    State photo(String id) => tester
        .state(find.byKey(ValueKey('recent-photo-$id'), skipOffstage: false));

    await show(['a', 'b']);
    final a = photo('a'), b = photo('b');
    await show(['new', 'a', 'b']);
    expect(photo('a'), same(a));
    expect(photo('b'), same(b));
    await show(['b', 'new', 'a']);
    expect(photo('a'), same(a));
    expect(photo('b'), same(b));
    await tester.pumpWidget(const SizedBox());
  });
}
