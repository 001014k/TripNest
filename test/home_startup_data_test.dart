import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/viewmodels/home/home_viewmodel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Splash and home share recent query', () async {
    var calls = 0;
    final response = Completer<List<Map<String, dynamic>>>();
    final vm = HomeDashboardViewModel(
        owner: () => 'a',
        markerLoader: () {
          calls++;
          return response.future;
        });
    addTearDown(vm.dispose);
    final splash = vm.ensureRecentMarkers();
    final home = vm.ensureRecentMarkers();
    expect(calls, 1);
    response.complete([
      {'id': 'first', 'title': '장소', 'address': '서울'}
    ]);
    await Future.wait([splash, home]);
    await vm.ensureRecentMarkers();
    expect(calls, 1);
    expect(vm.loadingRecentMarkers, isFalse);
  });
  test('Failed startup can retry and a different account reloads', () async {
    var calls = 0;
    var owner = 'a';
    final vm = HomeDashboardViewModel(
        owner: () => owner,
        markerLoader: () async {
          calls++;
          if (calls == 1) throw StateError('offline');
          return [];
        });
    addTearDown(vm.dispose);
    await vm.ensureRecentMarkers();
    expect(vm.recentMarkersError, isNotNull);
    await vm.ensureRecentMarkers();
    expect(vm.recentMarkersError, isNull);
    expect(calls, 2);
    owner = 'b';
    await vm.ensureRecentMarkers();
    expect(calls, 3);
  });
}
