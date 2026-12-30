import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/map/map_marker_repository.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:google_maps_cluster_manager/google_maps_cluster_manager.dart'
    as clusters;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/viewmodels/map/mapsample_viewmodel.dart';
import 'package:fluttertrip/models/places/place_model.dart';

final bounds = LatLngBounds(
    southwest: const LatLng(37, 126), northeast: const LatLng(38, 128));

class FakeMapPlatform extends GoogleMapsFlutterPlatform {
  @override
  Future<double> getZoomLevel({required int mapId}) async => 12;
  @override
  Future<LatLngBounds> getVisibleRegion({required int mapId}) async => bounds;
}

class FakeController extends Fake implements GoogleMapController {
  final updates = <CameraUpdate>[];
  @override
  int get mapId => 1;
  @override
  Future<double> getZoomLevel() async => 12;
  @override
  Future<void> animateCamera(CameraUpdate update, {Duration? duration}) async {
    updates.add(update);
  }

  @override
  Future<LatLngBounds> getVisibleRegion() async => bounds;
}

class FakeMarkerRepository extends MapMarkerRepository {
  FakeMarkerRepository() : super(Supabase.instance.client);
  @override
  Future<List<Map<String, dynamic>>> loadOwn() async => [
        {'id': '1', 'lat': 37.5, 'lng': 127},
        {'id': '2', 'lat': 37.5001, 'lng': 127},
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Cluster taps zoom before and after restoring all places', () async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://example.supabase.co',
        publishableKey: 'test',
        authOptions: const FlutterAuthClientOptions(autoRefreshToken: false));
    final previous = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = FakeMapPlatform();
    final vm = MapSampleViewModel(markerRepository: FakeMarkerRepository());
    final controller = FakeController();
    vm.controller = controller;
    final places = [
      Place(id: '1', title: 'A', snippet: '', latLng: const LatLng(37.5, 127)),
      Place(
          id: '2', title: 'B', snippet: '', latLng: const LatLng(37.5001, 127)),
    ];
    // DB를 건드리지 않고 메모리에 내 장소 마커를 미리 넣어 둡니다.
    await vm.loadMarkers();
    await vm.applyKeywords({});
    vm.showAllMarkers();
    // 저장한 마커를 눌러도 시트를 여는 콜백까지 전달돼야 해요.
    Marker? tappedPlace;
    vm.onMarkerTappedCallback = (marker) => tappedPlace = marker;
    await vm.onMarkerTapped(const MarkerId('1'));
    expect(tappedPlace?.markerId, const MarkerId('1'));
    expect(vm.selectedMarker?.markerId, const MarkerId('1'));
    controller.updates.clear();
    await vm.applyMarkersToCluster(controller);
    final cluster = clusters.Cluster<Place>.fromItems(places);
    final first = await vm.clusterManager!.markerBuilder(cluster);
    first.onTap!();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(controller.updates, hasLength(1));
    expect(controller.updates.last.toJson(), [
      'newLatLngZoom',
      [cluster.location.latitude, cluster.location.longitude],
      14.0
    ]);
    vm.setFilteredMarkers(
        [Marker(markerId: const MarkerId('1'), position: places.first.latLng)]);
    vm.clearPolylines();
    vm.setSelectedListId(null);
    vm.showAllMarkers();
    expect(vm.filteredMarkers, hasLength(2));
    expect(identical(vm.controller, controller), isTrue);
    final restored = await vm.clusterManager!.markerBuilder(cluster);
    restored.onTap!();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(controller.updates, hasLength(2));
    expect(controller.updates.last.toJson(), controller.updates.first.toJson());
    // 출처 집계는 지도에 표시된 클러스터 수가 아닌 실제 장소 수를 사용합니다.
    expect(vm.visibleOwnPlaceCount, 2);
    expect(vm.visibleSharedPlaceCount, 0);
    vm.setFilteredMarkers([
      Marker(markerId: const MarkerId('1'), position: places.first.latLng),
      Marker(markerId: const MarkerId('shared'), position: places.last.latLng),
    ]);
    expect(vm.visibleOwnPlaceCount, 1);
    expect(vm.visibleSharedPlaceCount, 1);
    vm.setFilteredMarkers([]);
    expect(vm.visibleOwnPlaceCount, 0);
    expect(vm.visibleSharedPlaceCount, 0);
    vm.controller = null;
    vm.dispose();
    GoogleMapsFlutterPlatform.instance = previous;
  });
}
