import '../../widgets/map/map_place_info_sheet.dart';
import '../../viewmodels/markers/marker_list_screen_viewmodel.dart';
import '../../navigation/app_tab_shell.dart';
import '../../widgets/common/soft_glass_surface.dart';
import '../../widgets/onboarding/screen_guide_target.dart';
import '../../widgets/map/map_loading_placeholder.dart';
import '../../widgets/map/route_order_sheet.dart';
import '../../widgets/map/selected_location_sheet.dart';
import '../../widgets/map/picked_location_sheet.dart';
import '../../widgets/places/address_photo_preview.dart';
import '../../widgets/places/place_keyword_icon.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/map/map_keyword_sheet.dart';
import '../../widgets/map/map_layer_sheet.dart';
import '../../widgets/map/map_trip_list_sheet.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:fluttertrip/views/markers/markercreationscreen_view.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../markers/markerdetail_view.dart';
import '../../viewmodels/map/mapsample_viewmodel.dart';
import '../../design/app_design.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/common/press_scale.dart';
import '../../design/app_springs.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import '../planner/chat_recommendation_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

/// 상세 화면에서 연 장소 중심 지도는 자체 컨트롤러를 사용합니다.
/// 이 지도를 닫아도 유지 중인 지도 탭의 컨트롤러나 콜백이 해제되지 않습니다.
class MapPreviewView extends StatelessWidget {
  const MapPreviewView(
      {super.key, this.initialMarkerId, this.initialListId, this.initialPlace});
  final Marker? initialPlace;
  final MarkerId? initialMarkerId;
  final String? initialListId;
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => MapSampleViewModel(),
        child: MapSampleView(
            initialMarkerId: initialMarkerId,
            initialListId: initialListId,
            initialPlace: initialPlace),
      );
}

class MapSampleView extends StatefulWidget {
  final MarkerId? initialMarkerId;
  final String? initialListId;

  final Marker? initialPlace;
  const MapSampleView(
      {super.key, this.initialMarkerId, this.initialListId, this.initialPlace});

  @override
  State<MapSampleView> createState() => _MapSampleViewState();
}

class _MapSampleViewState extends State<MapSampleView> {
  late MapSampleViewModel _viewModel;
  GoogleMapController? _controller; // late를 추가하면 오류가 뜨고 삭제하면 해당 위치에 대한 결과가 뜸
  final Map<MarkerId, String> _markerKeywords = {};
  final TextEditingController _searchController = TextEditingController();
  final DraggableScrollableController _searchSheetController =
      DraggableScrollableController();
  bool _isMapInitialized = false;
  bool _hasLoadedMarkers = false;
  bool _filterLoading = false;
  LatLng? _pendingLatLng;
  bool _initialPlaceSaved = false;
  bool _initialPlaceDismissed = false;
  bool _wasActive = true;
  final _markerCallbacksReady = Completer<void>();

  Future<void> _refreshSavedPlaces() async {
    try {
      final listId = _viewModel.selectedListId;
      if (listId == null) {
        await _viewModel.loadMarkers();
        await _viewModel.fetchAllAccessibleMarkers();
        await _viewModel
            .applyKeywords(Set<String>.of(_viewModel.activeKeywords));
      } else {
        await _viewModel.loadMarkersForList(listId);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('저장한 장소를 갱신하지 못했어요. 다시 시도해 주세요.'));
      }
    }
  }

  Future<void> _showMapPlaceInfo() async {
    final managePlaces = await showAppSheet<bool>(
      context: context,
      builder: (_) => const MapPlaceInfoSheet(),
    );
    if (!mounted || managePlaces != true) return;
    await _openSavedPlaces();
  }

  Future<void> _openSavedPlaces() async {
    await Navigator.pushNamed(context, '/marker_list');
    if (mounted) await _refreshSavedPlaces();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    _viewModel = context.read<MapSampleViewModel>();
    final active = AppTabVisibility.maybeOf(context)?.active ?? true;
    if (active && !_wasActive && _hasLoadedMarkers) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshSavedPlaces();
      });
    }
    _wasActive = active;

    // 검색 마커 클릭 처리
    _viewModel.onSearchMarkerTapped = (Marker marker) async {
      debugPrint("✅ [Search Marker Tap] 클릭됨 → ${marker.markerId.value}");

      if (widget.initialPlace?.markerId == marker.markerId) {
        final lookup = _viewModel.findSavedPlace(marker);
        final proceed = await showModalBottomSheet<bool>(
          context: context,
          sheetAnimationStyle: AppSpring.sheetStyle(context),
          isScrollControlled: true,
          builder: (sheetContext) => FutureBuilder<String?>(
            future: lookup,
            builder: (_, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const MapPlaceLoadingSheet();
              }
              if (snapshot.hasError) {
                return const SafeArea(
                    child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('저장 여부를 확인하지 못했어요. 잠시 후 다시 시도해 주세요.')));
              }
              return SelectedLocationSheet(
                marker: marker,
                currentLocation: _viewModel.currentLocation,
                onAdd: () => Navigator.pop(sheetContext, true),
                actionLabel: snapshot.data == null ? '내 지도에 추가하기' : '저장한 장소 보기',
                isTemporary: snapshot.data == null,
                isSaved: snapshot.data != null,
              );
            },
          ),
        );
        if (!mounted) return;
        setState(() => _initialPlaceDismissed = true);
        if (proceed != true) return;
        if (await _showExistingPlace(marker)) return;
      }
      if (!mounted) return;
      final confirmed = widget.initialPlace?.markerId == marker.markerId
          ? true
          : await showModalBottomSheet<bool>(
              context: context,
              sheetAnimationStyle: AppSpring.sheetStyle(context),
              isScrollControlled: true,
              showDragHandle: false,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(28))),
              builder: (sheet) => SelectedLocationSheet(
                marker: marker,
                metadata: _viewModel.searchPlaceMetadata[marker.markerId.value],
                currentLocation: _viewModel.currentLocation,
                onAdd: () => Navigator.pop(sheet, true),
              ),
            );
      if (!mounted) return;
      if (widget.initialPlace?.markerId == marker.markerId) {
        setState(() => _initialPlaceDismissed = true);
      }
      if (confirmed != true) return;
      final result = await Navigator.push(
        context,
        AppPageRoute(
          motion: AppMotion.editor,
          builder: (context) => MarkerCreationScreen(
            initialLatLng: marker.position,
            initialTitle: marker.infoWindow.title,
            initialAddress: marker.infoWindow.snippet,
            initialPlaceId: _viewModel
                .searchPlaceMetadata[marker.markerId.value]?['id']
                ?.toString(),
          ),
        ),
      );

      if (result != null && result is Map<String, dynamic>) {
        if (!mounted) return;
        if (widget.initialPlace?.markerId == marker.markerId &&
            await _showExistingPlace(marker)) {
          return;
        }
        if (!mounted) return;
        final saved = await _viewModel.addMarker(
          title: result['title'],
          snippet: result['snippet'],
          position: marker.position,
          keyword: result['keyword'],
          address: result['address'] ?? '',
          listId: result['listId'],
          onTapCallback: (id) => _viewModel.onMarkerTapped(id),
        );

        if (!mounted) return;
        if (!saved) {
          ScaffoldMessenger.of(context)
              .showSnackBar(appSnackBar('장소를 저장하지 못했어요. 다시 시도해 주세요.'));
          return;
        }
        HapticFeedback.lightImpact();
        if (widget.initialPlace?.markerId == marker.markerId) {
          setState(() => _initialPlaceSaved = true);
        }
        _viewModel.clearSearchResults();

        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar('장소를 저장했어요'),
        );
      }
    };

    // onSearchCompleted를 이렇게 변경하세요
    _viewModel.onSearchCompleted = (List<Marker> searchMarkers) async {
      if (searchMarkers.isEmpty) return;

      debugPrint("✅ 검색 완료 - ${searchMarkers.length}개 마커 → 카메라 이동 시도");

      final positions = searchMarkers.map((m) => m.position).toList();
      if (positions.isEmpty) return;

      LatLng southwest = positions.reduce((a, b) => LatLng(
            a.latitude < b.latitude ? a.latitude : b.latitude,
            a.longitude < b.longitude ? a.longitude : b.longitude,
          ));

      LatLng northeast = positions.reduce((a, b) => LatLng(
            a.latitude > b.latitude ? a.latitude : b.latitude,
            a.longitude > b.longitude ? a.longitude : b.longitude,
          ));

      final bounds = LatLngBounds(southwest: southwest, northeast: northeast);

      // controller가 준비될 때까지 기다리는 함수
      Future<void> moveCamera() async {
        if (_controller != null) {
          try {
            await _controller!.animateCamera(
              CameraUpdate.newLatLngBounds(bounds, 120.0),
            );
            debugPrint("✅ 카메라 이동 성공!");
            return;
          } catch (e) {
            debugPrint("❌ animateCamera 실패: $e");
          }
        }

        // controller가 아직 null이면 GoogleMap이 완전히 빌드될 때까지 대기
        debugPrint("⏳ controller null → GoogleMap 빌드 대기");

        // GoogleMap이 onMapCreated 될 때까지 최대 1.5초 대기
        int attempts = 0;
        while (_controller == null && attempts < 15) {
          await Future.delayed(const Duration(milliseconds: 100));
          attempts++;
        }

        if (_controller != null) {
          try {
            await _controller!.animateCamera(
              CameraUpdate.newLatLngBounds(bounds, 120.0),
            );
            debugPrint("✅ 대기 후 카메라 이동 성공!");
          } catch (e) {
            debugPrint("❌ 대기 후에도 이동 실패: $e");
          }
        } else {
          debugPrint("❌ 최종 실패: controller가 초기화되지 않음");

          // 최후의 수단: 첫 번째 마커 위치로 이동
          if (searchMarkers.isNotEmpty) {
            _controller?.animateCamera(
              CameraUpdate.newLatLngZoom(searchMarkers.first.position, 14.0),
            );
          }
        }
      }

      // 이동 실행
      moveCamera();
    };
  }

  @override
  void dispose() {
    // dispose 단계에서는 비활성화된 context로 Provider를 조회하지 않습니다.
    _searchController.dispose();
    _searchSheetController.dispose();
    _viewModel.detachMap();
    _viewModel.onSearchMarkerTapped = null;
    _viewModel.onSearchCompleted = null;

    super.dispose();
  }

  /// 저장한 장소를 못 불러오면 빈 지도만 보여 장소가 사라진 것처럼 보이지 않도록
  /// 실패를 알리고 다시 시도할 수 있게 합니다.
  void _showPlacesLoadError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(appSnackBar('저장한 장소를 불러오지 못했어요. 연결을 확인해 주세요.',
          actionLabel: '다시 시도', onAction: _reloadPlaces));
  }

  Future<void> _reloadPlaces() async {
    final viewModel = context.read<MapSampleViewModel>();
    try {
      await viewModel.loadMarkers();
      final controller = _controller;
      if (controller != null && mounted) {
        await viewModel.applyMarkersToCluster(controller);
      }
    } catch (error) {
      debugPrint('장소 다시 불러오기 실패: $error');
      _showPlacesLoadError();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final viewModel = context.read<MapSampleViewModel>();
      try {
        await viewModel.loadMarkers();
      } catch (error) {
        debugPrint('지도 초기 마커 조회 실패: $error');
        _showPlacesLoadError();
      }
      if (!mounted) return;

      viewModel.onMarkerTappedCallback = (marker) async {
        String keyword = viewModel.getKeywordByMarkerId(marker.markerId.value);
        final selectedListId =
            context.read<MapSampleViewModel>().selectedListId;

        await showModalBottomSheet(
          context: context,
          sheetAnimationStyle: AppSpring.sheetStyle(context),
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (_) => Container(
            decoration: BoxDecoration(
              color: AppDesign.cardBg,
              borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppDesign.radiusLarge)),
              boxShadow: AppDesign.elevatedShadow,
            ),
            child: MarkerInfoBottomSheet(
              marker: marker,
              keyword: keyword.isNotEmpty ? keyword : '',
              listId: selectedListId ?? 'default_list_id',
              onSave: (marker, keyword, address) async {
                // 저장 처리
              },
              onDelete: (m) {
                // 삭제 처리
              },
              onBookmark: (m) {
                // 북마크 처리
              },
              navigateToMarkerDetailPage: (_, m) async {
                await Navigator.push(
                  context,
                  AppPageRoute(
                    builder: (_) => MarkerDetailView(
                      marker: m,
                      keyword: keyword,
                    ),
                  ),
                );
                if (mounted) await _refreshSavedPlaces();
              },
            ),
          ),
        );
        if (mounted) await _refreshSavedPlaces();
      };

      if (!_markerCallbacksReady.isCompleted) _markerCallbacksReady.complete();
      final initialMarkerId = (widget).initialMarkerId;
      if (initialMarkerId != null) {
        await viewModel.onMarkerTapped(initialMarkerId);
      }
    });
  }

  Future<bool> _showExistingPlace(Marker place) async {
    try {
      final id = await _viewModel.findSavedPlace(place);
      if (!mounted) return true;
      if (id == null) return false;
      await _viewModel.loadMarkers();
      if (!mounted) return true;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('이미 내 지도에 저장된 장소예요.'));
      setState(() => _initialPlaceSaved = true);
      await _viewModel.onMarkerTapped(MarkerId(id));
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('저장 여부를 확인하지 못했어요. 잠시 후 다시 시도해 주세요.'));
      }
      return true;
    }
  }

  void _onMapTapped(BuildContext context, LatLng latLng) async {
    // 되돌릴 수 있는 저장이라 확인 다이얼로그 없이 고른 위치 시트를 바로 엽니다.
    final bool? shouldAddMarker = await showAppSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (_) => PickedLocationSheet(latLng: latLng));
    if (shouldAddMarker == true) {
      if (!context.mounted) return;
      setState(() {
        _pendingLatLng = latLng;
      });
      _navigateToMarkerCreationScreen(context, latLng);
    }
  }

  void _navigateToMarkerCreationScreen(
      BuildContext context, LatLng latLng) async {
    final result = await Navigator.push(
      context,
      AppPageRoute(
        motion: AppMotion.editor,
        builder: (BuildContext context) =>
            MarkerCreationScreen(initialLatLng: latLng),
      ),
    );

    if (result != null && _pendingLatLng != null) {
      if (!context.mounted) return;
      final keyword = result['keyword'] ?? 'default';
      final listId = result['listId'];
      final address = result['address'] ?? '';
      context.read<MapSampleViewModel>().addMarker(
            title: result['title'],
            snippet: result['snippet'],
            position: _pendingLatLng!,
            keyword: keyword,
            address: address,
            listId: listId,
            onTapCallback: (markerId) {
              context.read<MapSampleViewModel>().onMarkerTapped(markerId);
            },
          );
      _pendingLatLng = null;
    }
  }

  Future<void> _showKeywordFilter() async {
    final vm = context.read<MapSampleViewModel>();
    final selected = await showAppSheet<Set<String>>(
      context: context,
      showDragHandle: true,
      builder: (_) => MapKeywordSheet(
          keywords: mapKeywordIcons, selected: vm.activeKeywords),
    );
    if (selected == null || !mounted) return;
    _searchController.clear();
    vm.clearSearchResults();
    vm.clearPolylines();
    vm.setSelectedListId(null);
    await vm.applyKeywords(selected);
  }

  /// 리스트별로 지도에 보일 장소를 고르는 레이어 시트입니다.
  Future<void> _showLayers() async {
    final vm = context.read<MapSampleViewModel>();
    List<Map<String, dynamic>> lists;
    try {
      lists = await vm.getUserLists();
    } catch (_) {
      lists = const [];
    }
    if (!mounted) return;
    final layers = <MapLayerItem>[
      for (final list in lists)
        if (list['id'] != null)
          MapLayerItem(
            id: list['id'].toString(),
            name: (list['name']?.toString().trim().isNotEmpty ?? false)
                ? list['name'].toString()
                : '이름 없는 리스트',
            count: vm.layerPlaceCount(list['id'].toString()),
          ),
    ];
    final unlisted = vm.layerPlaceCount(MapSampleViewModel.unlistedLayerId);
    if (unlisted > 0 || layers.isEmpty) {
      layers.add(MapLayerItem(
          id: MapSampleViewModel.unlistedLayerId,
          name: '리스트 없이 저장한 장소',
          count: unlisted,
          icon: Icons.place_outlined));
    }
    // 특정 리스트만 보던 중이면 전체 보기로 돌아간 뒤 레이어를 적용해요.
    if (vm.selectedListId != null) {
      vm.clearPolylines();
      vm.setSelectedListId(null);
    }
    await showAppSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => MapLayerSheet(
        layers: layers,
        hidden: vm.hiddenLayers,
        onChanged: (hidden) async {
          await vm.setHiddenLayers(hidden);
          vm.showAllMarkers();
        },
      ),
    );
  }

  void showUserLists(BuildContext context, {bool fromGuide = false}) async {
    List<Map<String, dynamic>> userLists =
        await context.read<MapSampleViewModel>().getUserLists();
    if (!mounted) return;

    if (userLists.isEmpty) {
      if (!context.mounted) return;
      if (fromGuide) {
        Navigator.pushNamed(context, '/list');
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar('저장한 리스트가 없어요'),
      );
      return;
    }
    if (!context.mounted) return;
    final viewModel = context.read<MapSampleViewModel>();
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppSpring.sheetStyle(context),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => MapTripListSheet(
        lists: userLists,
        selectedListId: viewModel.selectedListId,
        onSelect: (listId) {
          viewModel.setSelectedListId(listId);
          Navigator.pop(sheetContext);
          showMarkersForSelectedList(listId);
        },
        onReset: () {
          viewModel.clearPolylines();
          viewModel.setSelectedListId(null);
          viewModel.showAllMarkers();
          Navigator.pop(sheetContext);
        },
      ),
    );
  }

  void showMarkersForSelectedList(String listId) async {
    if (!mounted) return;
    final viewModel = context.read<MapSampleViewModel>();
    setState(() => _filterLoading = true);
    try {
      await viewModel.loadMarkersForList(listId);
    } finally {
      if (mounted) setState(() => _filterLoading = false);
    }

    if (!mounted) return;

    final markers = List<Marker>.of(viewModel.orderedMarkers);

    if (markers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar('이 리스트에 담긴 장소가 없어요'),
      );
      return;
    }

    Map<String, Map<String, String>> markerDetailsMap = {};
    await Future.wait(
      markers.map((marker) async {
        final details =
            await viewModel.fetchMarkerDetail(marker.markerId.value);
        markerDetailsMap[marker.markerId.value] = details;
      }),
    );

    if (!mounted) return;
    final parentContext = context;
    showModalBottomSheet(
      context: context,
      sheetAnimationStyle: AppSpring.sheetStyle(context),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .85,
        minChildSize: .45,
        maxChildSize: .95,
        builder: (context, controller) => ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => RouteOrderSheet(
                  controller: controller,
                  places: viewModel.orderedMarkers.map((marker) {
                    final details =
                        markerDetailsMap[marker.markerId.value] ?? {};
                    return RouteOrderPlace(
                        id: marker.markerId.value,
                        title: details['title'] ?? '제목 없음',
                        address: details['address'] ?? '',
                        keyword: details['keyword'] ?? '장소');
                  }).toList(),
                  onReorder: (oldIndex, newIndex) async {
                    HapticFeedback.lightImpact();
                    await viewModel.reorderMarkers(oldIndex, newIndex, listId);
                  },
                  onPlace: (id) {
                    Navigator.pop(sheetContext);
                    viewModel.onMarkerTapped(MarkerId(id));
                  },
                  onMap: () {
                    Navigator.pop(sheetContext);
                    viewModel.showPolyline();
                  },
                  onBack: () {
                    Navigator.pop(sheetContext);
                    showUserLists(parentContext);
                  },
                  onStart: () async {
                    Navigator.pop(sheetContext);
                    await viewModel.startOrderedRoute();
                    if (!parentContext.mounted) return;
                    ScaffoldMessenger.of(parentContext)
                        .showSnackBar(appSnackBar('고른 순서대로 경로를 보여 드려요.'));
                  },
                )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<String> keywords = context.read<MapSampleViewModel>().keywords;
    final searchResults = context.watch<MapSampleViewModel>().searchResults;
    // extendBody인 탭 셸은 겹쳐진 탐색 메뉴 높이를 MediaQuery의
    // bottom padding으로 전달합니다. 내부 Scaffold가 이를 제거하기 전에 보관합니다.
    final navigationClearance = AppTabVisibility.maybeOf(context) != null
        ? MediaQuery.paddingOf(context).bottom
        : 0.0;
    final controlsBottom = navigationClearance + 6;
    return Scaffold(
      backgroundColor: Colors.white,
      // 지도는 메뉴 뒤까지 펼치고 controlsBottom으로 버튼을 별도 배치합니다.
      bottomNavigationBar: AppTabVisibility.maybeOf(context) == null
          ? const TripNestNavigation(currentRoute: '/map')
          : null,
      body: LayoutBuilder(
          builder: (context, mapConstraints) => Stack(
                children: [
                  Consumer<MapSampleViewModel>(
                    builder: (context, viewModel, child) {
                      return GoogleMap(
                        style: viewModel.mapStyle,
                        padding: EdgeInsets.only(
                            top: MediaQuery.paddingOf(context).top + 126,
                            bottom: navigationClearance + 24),
                        gestureRecognizers: <Factory<
                            OneSequenceGestureRecognizer>>{
                          Factory<OneSequenceGestureRecognizer>(
                              () => EagerGestureRecognizer()),
                        },
                        onMapCreated: (GoogleMapController controller) async {
                          if (_isMapInitialized) return;
                          _isMapInitialized = true;

                          // View 로컬 컨트롤러에 할당
                          setState(() {
                            _controller = controller;
                          });
                          viewModel.controller = controller; //viewmodel에도 전달
                          try {
                            await viewModel.initializeMapMarkers(controller);
                          } catch (error) {
                            debugPrint('지도 장소 초기화 실패: $error');
                            _showPlacesLoadError();
                          }
                          if (mounted) {
                            setState(() => _hasLoadedMarkers = true);
                          }

                          // 핵심 수정: initialMarkerId가 있으면 내 위치 이동 안 함!
                          if (widget.initialMarkerId == null &&
                              widget.initialPlace == null &&
                              viewModel.currentLocation != null) {
                            // 처음 앱 켤 때만 내 위치로 이동
                            controller.animateCamera(
                              CameraUpdate.newCameraPosition(
                                CameraPosition(
                                  target: LatLng(
                                      viewModel.currentLocation!.latitude,
                                      viewModel.currentLocation!.longitude),
                                  zoom: 15,
                                ),
                              ),
                            );
                          }
                          // iOS일 경우 네이티브 채널 안정화를 위해 약간 지연
                          if (Platform.isIOS) {
                            await Future.delayed(
                                const Duration(milliseconds: 300));
                          }

                          // 저장된 마커의 콜백 준비가 끝난 뒤 해당 장소를 엽니다.
                          // 여기서 프레임 후 콜백을 사용하면 다음 프레임이 없어 실행되지 않을 수 있습니다.
                          await _markerCallbacksReady.future;
                          if (!mounted) return;
                          await viewModel.applyMarkersToCluster(controller);
                          if (!mounted) return;
                          if (widget.initialPlace != null) {
                            await controller.animateCamera(
                                CameraUpdate.newLatLngZoom(
                                    widget.initialPlace!.position, 16));
                            if (mounted) {
                              viewModel.onSearchMarkerTapped
                                  ?.call(widget.initialPlace!);
                            }
                          }
                          if (widget.initialListId != null && mounted) {
                            viewModel.setSelectedListId(widget.initialListId);
                            showMarkersForSelectedList(widget.initialListId!);
                          }
                        },
                        initialCameraPosition: CameraPosition(
                          target: widget.initialPlace?.position ??
                              LatLng(
                                viewModel.currentLocation?.latitude ??
                                    viewModel.seoulCityHall.latitude,
                                viewModel.currentLocation?.longitude ??
                                    viewModel.seoulCityHall.longitude,
                              ),
                          zoom: 15.0,
                        ),
                        zoomControlsEnabled: false,
                        myLocationEnabled: true,
                        myLocationButtonEnabled: false,
                        markers: {
                          // 1. 기존 사용자 마커들 (클러스터 등)
                          ...viewModel.displayMarkers,
                          if (widget.initialPlace != null &&
                              !_initialPlaceSaved &&
                              !_initialPlaceDismissed)
                            widget.initialPlace!.copyWith(
                                onTapParam: () => viewModel.onSearchMarkerTapped
                                    ?.call(widget.initialPlace!)),

                          // 2. 검색 결과 마커들 전체 추가 ← 이게 핵심!!
                          ...viewModel.searchResults,

                          // 3. 임시 마커 (첫 번째 결과 강조용, 선택사항)
                          if (viewModel.temporaryMarker != null)
                            viewModel.temporaryMarker!.copyWith(
                              onTapParam: () {
                                final LatLng latLng =
                                    viewModel.temporaryMarker!.position;
                                _onMapTapped(context, latLng);
                              },
                            ),
                        }
                            // 표시용 복사본만 기본 말풍선을 차단합니다. ViewModel의
                            // 제목·주소와 마커별 onTap(하단창/클러스터 확대)은 유지합니다.
                            .map((marker) => marker.copyWith(
                                  consumeTapEventsParam: true,
                                  infoWindowParam: InfoWindow.noText,
                                ))
                            .toSet(),

                        polylines: {
                          if (viewModel.polygonPoints.length >= 2)
                            Polyline(
                              polylineId: PolylineId('ordered_polyline'),
                              points: viewModel.polygonPoints,
                              color: AppDesign.travelBlue,
                              width: 5,
                            ),
                        },
                        //onTap: (latLng) => _onMapTapped(context, latLng),
                        onCameraMove: (position) {
                          viewModel.onCameraMove(position);
                        },
                        onCameraIdle: () {
                          viewModel.onCameraIdle();
                        },
                      );
                    },
                  ),
                  Positioned.fill(
                      child: IgnorePointer(
                          child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    child: _controller == null
                        ? const MapLoadingPlaceholder()
                        : const SizedBox.expand(),
                  ))),
                  if (_controller != null &&
                      (!_hasLoadedMarkers || _filterLoading))
                    Positioned(
                        top: MediaQuery.paddingOf(context).top + 130,
                        left: 20,
                        right: 20,
                        child: IgnorePointer(
                            child: Center(
                                child: Chip(
                          backgroundColor: Colors.white,
                          avatar: const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                          label: Text(_filterLoading
                              ? '선택한 장소 불러오는 중…'
                              : '저장한 장소 불러오는 중…'),
                        )))),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                          16, MediaQuery.paddingOf(context).top + 8, 16, 0),
                      child: Column(children: [
                        SoftGlassSurface(
                          radius: 32,
                          liquid: true,
                          child: Row(children: [
                            IconButton(
                                tooltip: '장소 검색',
                                icon: const Icon(Icons.search, size: 24),
                                onPressed: () => _viewModel
                                    .onSearchSubmitted(_searchController.text)),
                            Expanded(
                                child: TextField(
                              controller: _searchController,
                              decoration: const InputDecoration(
                                  hintText: '어디로 떠날까요?',
                                  filled: true,
                                  fillColor: Colors.transparent,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  hintStyle:
                                      TextStyle(color: AppDesign.subtleText),
                                  contentPadding:
                                      EdgeInsets.symmetric(vertical: 16)),
                              onSubmitted: _viewModel.onSearchSubmitted,
                              onChanged: (value) {
                                if (value.trim().isEmpty) {
                                  _viewModel.clearSearchResults();
                                } else {
                                  _viewModel.updateSearchResults(value);
                                }
                              },
                            )),
                            IconButton(
                                tooltip: '장소 관리',
                                onPressed: _openSavedPlaces,
                                icon: const Icon(
                                    Icons.edit_location_alt_outlined,
                                    size: 24)),
                            Badge(
                              isLabelVisible: context
                                  .watch<MapSampleViewModel>()
                                  .hasHiddenLayers,
                              smallSize: 8,
                              backgroundColor: TN.primary,
                              offset: const Offset(-8, 8),
                              child: IconButton(
                                  tooltip: '지도 레이어',
                                  onPressed: _showLayers,
                                  icon: const Icon(Icons.layers_outlined,
                                      size: 24)),
                            ),
                            ScreenGuideTarget(
                                guide: FeatureGuide.keywords,
                                onTry: _showKeywordFilter,
                                child: IconButton(
                                    tooltip: '장소 필터',
                                    onPressed: _showKeywordFilter,
                                    icon: const Icon(Icons.tune_rounded,
                                        size: 24))),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  if (_hasLoadedMarkers &&
                      widget.initialPlace == null &&
                      context
                          .watch<MapSampleViewModel>()
                          .filteredMarkers
                          .isEmpty &&
                      searchResults.isEmpty)
                    Center(
                      child: IgnorePointer(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 32),
                          padding: const EdgeInsets.all(AppDesign.spacing20),
                          decoration: BoxDecoration(
                            color: AppDesign.cardBg,
                            borderRadius:
                                BorderRadius.circular(AppDesign.radiusMedium),
                            boxShadow: AppDesign.softShadow,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.place_outlined,
                                  color: AppDesign.primary, size: 28),
                              const SizedBox(height: AppDesign.spacing12),
                              const Text('표시할 장소가 없어요',
                                  style: AppDesign.headingSmall),
                              const SizedBox(height: AppDesign.spacing8),
                              Text(
                                '검색하거나 필터·지도 레이어를 바꿔 보세요',
                                style: AppDesign.bodyMedium.copyWith(
                                  color: AppDesign.secondaryText,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 76,
                    left: 0,
                    right: 0,
                    child: SizedBox(
                        height: 42,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: keywords.take(4).length + 1,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (context, index) {
                            final vm = context.watch<MapSampleViewModel>();
                            final keyword =
                                index == 0 ? '전체' : keywords[index - 1];
                            final active = index == 0
                                ? vm.activeKeywords.isEmpty
                                : vm.activeKeywords.contains(keyword);
                            final chip = Center(
                              child: SoftGlassSurface(
                                radius: 24,
                                liquid: true,
                                child: ActionChip(
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  elevation: 0,
                                  pressElevation: 0,
                                  surfaceTintColor: Colors.transparent,
                                  backgroundColor: active
                                      ? const Color(0xFF202020)
                                          .withValues(alpha: .9)
                                      : Colors.transparent,
                                  disabledColor: active
                                      ? const Color(0xFF202020)
                                          .withValues(alpha: .9)
                                      : Colors.transparent,
                                  side: BorderSide.none,
                                  shape: const StadiumBorder(),
                                  avatar: index == 0
                                      ? null
                                      : Icon(mapKeywordIcons[keyword],
                                          size: 18,
                                          color: active
                                              ? Colors.white
                                              : const Color(0xFF202020)),
                                  label: Text(
                                      {'호텔': '숙소', '음식점': '맛집'}[keyword] ??
                                          keyword,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: active
                                              ? Colors.white
                                              : const Color(0xFF202020))),
                                  onPressed: _filterLoading
                                      ? null
                                      : () async {
                                          setState(() => _filterLoading = true);
                                          try {
                                            if (index == 0) {
                                              for (final key in vm
                                                  .activeKeywords
                                                  .toList()) {
                                                await vm.toggleKeyword(key);
                                              }
                                            } else {
                                              await vm.toggleKeyword(keyword);
                                            }
                                          } finally {
                                            if (mounted) {
                                              setState(
                                                  () => _filterLoading = false);
                                            }
                                          }
                                        },
                                ),
                              ),
                            );
                            if (index != 0) return chip;
                            return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SoftGlassSurface(
                                    radius: 24,
                                    liquid: true,
                                    child: IconButton(
                                      tooltip: '지도 장소 안내',
                                      icon: const Icon(Icons.info_outline,
                                          size: 20),
                                      style: IconButton.styleFrom(
                                          backgroundColor: Colors.transparent),
                                      onPressed: _showMapPlaceInfo,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  chip,
                                ]);
                          },
                        )),
                  ),
                  // 검색 결과 바텀시트 - 리디자인
                  if (context
                      .read<MapSampleViewModel>()
                      .searchResults
                      .isNotEmpty) ...[
                    DraggableScrollableSheet(
                      controller: _searchSheetController,
                      initialChildSize: 0.4,
                      minChildSize: 0.0,
                      maxChildSize: 0.6,
                      snap: true,
                      snapSizes: [0.0, 0.4],
                      builder: (context, scrollController) {
                        return Container(
                          decoration: BoxDecoration(
                            gradient: AppDesign.backgroundGradient,
                            borderRadius: BorderRadius.vertical(
                                top: Radius.circular(AppDesign.radiusLarge)),
                            boxShadow: AppDesign.elevatedShadow,
                          ),
                          child: ListView(
                            controller: scrollController,
                            padding: EdgeInsets.zero,
                            children: [
                              // 드래그 핸들
                              Center(
                                child: Container(
                                  width: 50,
                                  height: 5,
                                  margin: EdgeInsets.symmetric(
                                      vertical: AppDesign.spacing12),
                                  decoration: BoxDecoration(
                                    color: AppDesign.borderColor,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              // 헤더
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: AppDesign.spacing20),
                                child: Row(
                                  children: [
                                    Icon(Icons.search,
                                        color: AppDesign.travelBlue),
                                    SizedBox(width: AppDesign.spacing8),
                                    Text('검색 결과',
                                        style: AppDesign.headingSmall),
                                    Spacer(),
                                    Text(
                                      '${context.read<MapSampleViewModel>().searchResults.length}개',
                                      style: AppDesign.caption.copyWith(
                                        color: AppDesign.travelBlue,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: AppDesign.spacing12),
                              // 검색 결과 리스트
                              ListView.separated(
                                padding: EdgeInsets.symmetric(
                                    horizontal: AppDesign.spacing16),
                                shrinkWrap: true,
                                physics: NeverScrollableScrollPhysics(),
                                itemCount: context
                                    .read<MapSampleViewModel>()
                                    .searchResults
                                    .length,
                                separatorBuilder: (context, index) =>
                                    SizedBox(height: AppDesign.spacing8),
                                itemBuilder: (context, index) {
                                  final marker = context
                                      .read<MapSampleViewModel>()
                                      .searchResults[index];
                                  final keyword =
                                      _markerKeywords[marker.markerId];
                                  final icon = mapKeywordIcons[keyword];

                                  return PressScale(
                                      child: Container(
                                    decoration: BoxDecoration(
                                      color: AppDesign.cardBg,
                                      borderRadius: BorderRadius.circular(
                                          AppDesign.radiusMedium),
                                      boxShadow: AppDesign.softShadow,
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(
                                            AppDesign.radiusMedium),
                                        onTap: () async {
                                          debugPrint(
                                              "검색 결과 클릭 → ${marker.markerId.value}");
                                          final viewModel = context
                                              .read<MapSampleViewModel>();

                                          // 컨트롤러 대기
                                          if (viewModel.controller == null) {
                                            debugPrint(
                                                "controller null → 기다리는 중...");
                                            await Future.delayed(
                                                const Duration(seconds: 5));
                                            if (viewModel.controller == null) {
                                              debugPrint(
                                                  "5초 후에도 controller 없음 → 포기");
                                              return;
                                            }
                                          }

                                          try {
                                            await viewModel.controller!
                                                .animateCamera(
                                              CameraUpdate.newCameraPosition(
                                                CameraPosition(
                                                  target: marker.position,
                                                  zoom: 17.0,
                                                ),
                                              ),
                                            );
                                            debugPrint("카메라 이동 성공!");
                                          } catch (e) {
                                            debugPrint("카메라 이동 실패: $e");
                                          }

                                          if (mounted) {
                                            viewModel.onSearchMarkerTapped
                                                ?.call(marker);
                                          }
                                        },
                                        child: Padding(
                                          padding: EdgeInsets.all(
                                              AppDesign.spacing16),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding: EdgeInsets.all(
                                                    AppDesign.spacing8),
                                                decoration: BoxDecoration(
                                                  gradient:
                                                      AppDesign.sunsetGradient,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          AppDesign
                                                              .radiusSmall),
                                                ),
                                                child: Icon(
                                                  Icons.location_on_rounded,
                                                  color: AppDesign.whiteText,
                                                  size: 20,
                                                ),
                                              ),
                                              SizedBox(
                                                  width: AppDesign.spacing12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      marker.infoWindow.title ??
                                                          'Untitled',
                                                      style: AppDesign
                                                          .bodyMedium
                                                          .copyWith(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                    if (marker.infoWindow
                                                            .snippet !=
                                                        null)
                                                      Text(
                                                        marker.infoWindow
                                                            .snippet!,
                                                        style:
                                                            AppDesign.caption,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              if (keyword != null &&
                                                  keyword.isNotEmpty)
                                                Container(
                                                  margin: EdgeInsets.only(
                                                      left: AppDesign.spacing8),
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        AppDesign.spacing12,
                                                    vertical:
                                                        AppDesign.spacing8,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: AppDesign.travelBlue
                                                        .withValues(alpha: 0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            AppDesign.radiusXL),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(icon,
                                                          color: AppDesign
                                                              .travelBlue,
                                                          size: 16),
                                                      SizedBox(
                                                          width: AppDesign
                                                              .spacing4),
                                                      Text(
                                                        keyword,
                                                        style: AppDesign.caption
                                                            .copyWith(
                                                          color: AppDesign
                                                              .travelBlue,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ));
                                },
                              ),
                              SizedBox(height: AppDesign.spacing16),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  AnimatedBuilder(
                    animation: _searchSheetController,
                    builder: (context, child) => Positioned(
                      bottom: searchResults.isEmpty
                          ? controlsBottom
                          : (mapConstraints.maxHeight *
                                      (_searchSheetController.isAttached
                                          ? _searchSheetController.size
                                          : .4) +
                                  12)
                              .clamp(controlsBottom, double.infinity)
                              .toDouble(),
                      right: 18,
                      child: Flex(
                        direction: searchResults.isEmpty
                            ? Axis.vertical
                            : Axis.horizontal,
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _MapGlassActionButton(
                            heroTag: 'btn_ai_chat',
                            tooltip: 'AI 여행 플래너',
                            onPressed: () => Navigator.push(
                                context,
                                AppPageRoute(
                                    builder: (_) =>
                                        const ChatRecommendationScreen())),
                            child:
                                const Icon(Icons.smart_toy_outlined, size: 27),
                          ),
                          SizedBox(
                              height: searchResults.isEmpty ? 12 : 0,
                              width: searchResults.isEmpty ? 0 : 12),
                          ScreenGuideTarget(
                              guide: FeatureGuide.routeOrder,
                              description:
                                  '이 버튼에서 여행 리스트를 선택해 보세요. 리스트를 선택하면 방문 순서 목록에서 장소를 길게 눌러 순서를 바꾸고 번호 핀으로 볼 수 있어요.',
                              onTry: () =>
                                  showUserLists(context, fromGuide: true),
                              child: _MapGlassActionButton(
                                heroTag: 'btn_list',
                                tooltip: '여행 리스트 선택 및 필터 초기화',
                                onPressed: () => showUserLists(context),
                                child: const Icon(
                                    Icons.format_list_bulleted_rounded,
                                    size: 27),
                              )),
                          SizedBox(
                              height: searchResults.isEmpty ? 12 : 0,
                              width: searchResults.isEmpty ? 0 : 12),
                          _MapGlassActionButton(
                            heroTag: 'btn_location',
                            tooltip: '현재 위치',
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                appSnackBar('현재 위치로 이동합니다'),
                              );
                              _viewModel.moveToCurrentLocation();
                            },
                            child:
                                const Icon(Icons.my_location_rounded, size: 27),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )),
    );
  }
}

/// 검색창과 같은 유리 표면을 사용하는 지도 액션 버튼입니다.
class _MapGlassActionButton extends StatelessWidget {
  const _MapGlassActionButton({
    required this.heroTag,
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });

  final String heroTag;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => SoftGlassSurface(
        radius: 28,
        liquid: true,
        child: SizedBox.square(
          dimension: 56,
          child: FloatingActionButton(
            heroTag: heroTag,
            tooltip: tooltip,
            onPressed: onPressed,
            shape: const CircleBorder(),
            backgroundColor: Colors.transparent,
            foregroundColor: const Color(0xFF202020),
            elevation: 0,
            focusElevation: 0,
            hoverElevation: 0,
            highlightElevation: 0,
            child: child,
          ),
        ),
      );
}

// MarkerInfoBottomSheet 위젯 리디자인
class MarkerInfoBottomSheet extends StatefulWidget {
  final Marker marker;
  final Future<void> Function(Marker, String, String) onSave;
  final Function(Marker) onDelete;
  final Function(Marker) onBookmark;
  final String keyword;
  final Function(BuildContext, Marker) navigateToMarkerDetailPage;
  final String listId;

  const MarkerInfoBottomSheet({
    super.key,
    required this.marker,
    required this.onSave,
    required this.onDelete,
    required this.onBookmark,
    required this.keyword,
    required this.navigateToMarkerDetailPage,
    required this.listId,
  });

  @override
  State<MarkerInfoBottomSheet> createState() => _MarkerInfoBottomSheetState();
}

class _MarkerInfoBottomSheetState extends State<MarkerInfoBottomSheet> {
  late String _title;
  String _address = '';
  late String _keyword;
  bool _isOwner = false;
  bool _detailLoaded = false;
  bool _managing = false;

  @override
  void initState() {
    super.initState();
    final pinTitle = widget.marker.infoWindow.title ?? '';
    _title = pinTitle.isEmpty ? '저장한 장소' : pinTitle;
    _keyword = widget.keyword;
    _fetchMarkerDetail();
  }

  Future<void> _fetchMarkerDetail() async {
    final viewModel = context.read<MapSampleViewModel>();
    final result =
        await viewModel.fetchMarkerDetail(widget.marker.markerId.value);
    if (!mounted) return;
    setState(() {
      _isOwner = result['is_owner'] == 'true';
      _detailLoaded = result.containsKey('is_owner');
      _title = result['title'] ?? _title;
      _address = (result['address'] ?? '').trim();
      if (_address.isEmpty) _address = '주소 정보가 없어요.';
      _keyword = result['keyword'] ?? _keyword;
    });
  }

  Future<void> _deleteSavedPlace() async {
    if (!_isOwner || _managing) return;
    setState(() => _managing = true);
    // 앱 전체에서 같이 쓰는 ViewModel로 지워야 장소 목록에도 바로 반영됩니다.
    final manager = context.read<MarkerListViewModel>();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AppConfirmDialog(
          title: '저장한 장소를 삭제할까요?',
          message: '$_title 장소를 삭제할까요?\n삭제하면 되돌릴 수 없어요.',
          confirmLabel: '장소 삭제',
          destructive: true,
          icon: Icons.delete_outline,
        ),
      );
      if (confirmed != true || !mounted) return;
      final success = await manager.deleteMarker(widget.marker.markerId.value);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar(success ? '저장한 장소를 삭제했어요.' : '삭제하지 못했어요. 다시 시도해 주세요.'));
      if (success) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _managing = false);
    }
  }

  void _openDetail() {
    Navigator.pop(context);
    widget.navigateToMarkerDetailPage(context, widget.marker);
  }

  Widget _badge(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
            color: const Color(0xFFF3F3F4),
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: const Color(0xFF303030)),
          const SizedBox(width: 6),
          Flexible(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MapSampleViewModel>();
    final listName = vm.selectedListName;
    final shared = vm.isSharedPlace(widget.marker.markerId.value);
    return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                    child: Container(
                        width: 36,
                        height: 5,
                        decoration: BoxDecoration(
                            color: const Color(0xFFBDBDBF),
                            borderRadius: BorderRadius.circular(8)))),
                const SizedBox(height: 16),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                      child: Wrap(spacing: 6, runSpacing: 6, children: [
                    _badge(
                        !_detailLoaded
                            ? Icons.hourglass_empty_rounded
                            : _isOwner
                                ? Icons.bookmark_outline_rounded
                                : Icons.people_outline_rounded,
                        !_detailLoaded
                            ? '장소 정보 확인 중'
                            : _isOwner
                                ? '내가 저장한 장소'
                                : '공유받은 장소'),
                    if (_isOwner && shared && listName != null)
                      _badge(Icons.people_outline_rounded, listName),
                  ])),
                  if (_isOwner)
                    PopupMenuButton<String>(
                      tooltip: '장소 더보기',
                      enabled: !_managing,
                      icon: const Icon(Icons.more_horiz_rounded),
                      onSelected: (value) {
                        if (value == 'delete') _deleteSavedPlace();
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                            value: 'delete',
                            child: Row(children: [
                              Icon(Icons.delete_outline_rounded,
                                  size: 20, color: AppDesign.travelStamp),
                              const SizedBox(width: 8),
                              Text('장소 삭제',
                                  style:
                                      TextStyle(color: AppDesign.travelStamp)),
                            ]))
                      ],
                    ),
                ]),
                const SizedBox(height: 18),
                LayoutBuilder(builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 300 ||
                      MediaQuery.textScalerOf(context).scale(14) > 21;
                  final details = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 큰 제목은 공통 기준처럼 자간을 약 -2% 좁힙니다.
                        Text(_title,
                            style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                                letterSpacing: -0.5,
                                color: AppDesign.primaryText)),
                        const SizedBox(height: 10),
                        Row(children: [
                          Icon(placeKeywordIcon(_keyword), size: 20),
                          const SizedBox(width: 7),
                          Expanded(
                              child: Text(_keyword.isEmpty ? '장소' : _keyword,
                                  style: const TextStyle(fontSize: 14)))
                        ]),
                        const SizedBox(height: 18),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.location_on_outlined, size: 17),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: Text(
                                      _address.isEmpty ? '주소 확인 중…' : _address,
                                      style: AppDesign.bodySmall.copyWith(
                                          height: 1.45,
                                          color: AppDesign.label2))),
                            ]),
                      ]);
                  // 사진 위에 'Google Maps' 출처 라벨이 들어갈 폭이 없으면
                  // AttributedPlacePhoto가 사진 대신 아이콘만 보여 줍니다.
                  // 100pt에서는 iOS 시스템 글꼴 기준으로 라벨 폭이 모자라
                  // 사진이 뜨지 않았으므로, 글자 크기에 맞춰 폭을 넓힙니다.
                  final photoWidth = narrow
                      ? double.infinity
                      : (MediaQuery.textScalerOf(context).scale(84) + 28)
                          .clamp(112.0, 160.0);
                  final photo = ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: photoWidth,
                        height: 108,
                        child: _detailLoaded
                            ? AddressPhotoPreview(
                                address: _address, title: _title, size: 108)
                            : const ColoredBox(
                                color: Color(0xFFF3F3F4),
                                child: Icon(Icons.photo_outlined,
                                    color: Colors.grey)),
                      ));
                  return narrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                              details,
                              const SizedBox(height: 12),
                              photo
                            ])
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                              Expanded(child: details),
                              const SizedBox(width: 16),
                              photo
                            ]);
                }),
                if (listName != null) ...[
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF1F1F3),
                        borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [
                      Icon(
                          shared
                              ? Icons.people_outline_rounded
                              : Icons.list_alt_rounded,
                          size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(listName,
                                style: AppDesign.bodyLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppDesign.primaryText)),
                            const SizedBox(height: 4),
                            Text(shared ? '함께 보는 여행 리스트' : '장소가 담긴 여행 리스트',
                                style: AppDesign.caption),
                          ]))
                    ]),
                  ),
                ],
                if (!_isOwner && _detailLoaded) ...[
                  const SizedBox(height: 12),
                  const Text('원본 수정·삭제는 저장한 사람만 할 수 있어요.',
                      style: AppDesign.caption),
                ],
                const SizedBox(height: 24),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _managing ? null : _openDetail,
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF202020),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(54),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      child: const Row(children: [
                        Expanded(
                            child: Text('장소 상세 보기',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600))),
                        Icon(Icons.arrow_forward_rounded, size: 22)
                      ]),
                    )),
              ]),
        ));
  }
}
