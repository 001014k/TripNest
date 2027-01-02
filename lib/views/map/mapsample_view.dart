import '../../services/location/location_access.dart';
import '../../widgets/location/ensure_location.dart';
import '../../widgets/places/displayed_place_photos.dart';
import '../../widgets/map/map_place_info_sheet.dart';
import '../../viewmodels/markers/marker_list_screen_viewmodel.dart';
import '../../navigation/app_tab_shell.dart';
import '../../widgets/onboarding/screen_guide_target.dart';
import '../../widgets/map/map_loading_placeholder.dart';
import '../../widgets/map/route_order_sheet.dart';
import '../../widgets/map/route_group_sheet.dart';
import '../../widgets/map/selected_location_sheet.dart';
import '../../widgets/map/map_place_panel.dart';
import '../../services/map/route_order.dart';
import '../../services/map/marker_icon_service.dart';
import '../../widgets/map/picked_location_sheet.dart';
import '../../widgets/places/place_preview_sheet.dart';
import '../../widgets/common/tn_parts.dart';
import '../../widgets/places/place_keyword_icon.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/map/map_keyword_sheet.dart';
import '../../widgets/map/map_layer_sheet.dart';
import '../../widgets/map/map_trip_list_sheet.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:fluttertrip/views/markers/markercreationscreen_view.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../markers/markerdetail_view.dart';
import '../../viewmodels/map/mapsample_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/markers/place_keywords.dart';
import '../../widgets/map/map_place_sheets.dart';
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

/// 지도 위 패널로 보고 있는 장소 하나입니다.
class _PlacePanel {
  _PlacePanel(this.marker, this.icon, this.anchor);
  final Marker marker;

  /// 번호 핀은 가운데가, 나머지 핀은 끝이 장소 위치입니다.
  final Offset anchor;

  /// 지도에 보이던 핀을 키운 그림입니다.
  BitmapDescriptor? icon;
  late final Widget child;
  final _done = Completer<Object?>();
  Future<Object?> get done => _done.future;

  void finish([Object? result]) {
    if (!_done.isCompleted) _done.complete(result);
  }
}

class _MapSampleViewState extends State<MapSampleView>
    with SingleTickerProviderStateMixin {
  /// 장소를 볼 때의 확대 정도입니다. 주변 길과 동네가 함께 보여요.
  static const _placeZoom = 16.0;

  _PlacePanel? _panel;
  bool _panelOpen = false;
  double _panelHeight = 0;
  // 지금 지도 여백이 장소 패널에 맞춰져 있는지입니다.
  bool _panelPadded = false;
  // 여백이 바뀌어 지도가 밀린 만큼 되돌릴 거리(위로 밀리면 양수)입니다.
  double _mapShift = 0;
  // 패널이 열린 뒤 지도를 직접 움직였으면 카메라를 다시 옮기지 않습니다.
  bool _mapTouched = false;
  Size _mapSize = Size.zero;
  EdgeInsets _mapPadding = EdgeInsets.zero;
  AppTabController? _tabs;
  late final AnimationController _panelMotion;
  late final CurvedAnimation _panelSlide;

  /// 장소 패널을 열고, 닫힐 때 결과를 돌려줍니다.
  /// 다른 장소로 바꿔 열리면 null로 끝나고 [_panelOpen]은 true로 남습니다.
  Future<T?> _showPlacePanel<T>(
      Marker marker, Widget Function(ValueChanged<T?> close) builder) async {
    if (!mounted) return null;
    FocusManager.instance.primaryFocus?.unfocus();
    // 번호 핀처럼 지금 지도에 보이는 그림을 그대로 키웁니다.
    // 다른 번호와 묶여 있어도 이 장소의 번호만 보여 줘요.
    var shown = marker;
    for (final item in _viewModel.visiblePlaces) {
      if (item.markerId == marker.markerId) shown = item;
    }
    final previous = _panel;
    final panel = _PlacePanel(
        marker,
        MarkerIconService.enlarged(shown.icon) ??
            (previous?.marker.markerId == marker.markerId
                ? previous?.icon
                : null),
        shown.anchor);
    panel.child = PlaceSheetScope(
        onClose: () => _closePanel(panel),
        child: builder((result) => _closePanel(panel, result)));
    setState(() {
      _panel = panel;
      _panelOpen = true;
      _listOpen = false;
      _panelHeight = 0;
      _mapTouched = false;
    });
    previous?.finish();
    _viewModel.focusPlace(marker.markerId.value);
    if (MediaQuery.disableAnimationsOf(context)) {
      _panelMotion.value = 1;
    } else {
      unawaited(_panelMotion.forward());
    }
    if (panel.icon == null) unawaited(_loadDefaultPin(panel));
    return await panel.done as T?;
  }

  Future<void> _loadDefaultPin(_PlacePanel panel) async {
    try {
      final pin = await MarkerIconService().createSearchMarker();
      if (mounted) {
        setState(() => panel.icon = MarkerIconService.enlarged(pin));
      }
    } catch (error) {
      debugPrint('강조 핀 그리기 실패: $error');
    }
  }

  void _closeOpenPanel() {
    final panel = _panel;
    if (panel != null && _panelOpen) _closePanel(panel);
  }

  void _closePanel(_PlacePanel panel, [Object? result]) {
    // 이미 다른 장소로 바뀐 뒤 늦게 도착한 닫기입니다.
    if (!mounted || !identical(panel, _panel) || !_panelOpen) return;
    setState(() => _panelOpen = false);
    _viewModel.focusPlace(null);
    void remove() {
      if (mounted && !_panelOpen && identical(panel, _panel)) {
        setState(() => _panel = null);
      }
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      _panelMotion.value = 0;
      remove();
    } else {
      _panelMotion.reverse().whenComplete(remove);
    }
    panel.finish(result);
  }

  void _onPanelHeight(double height) {
    if (!_panelOpen) return;
    final focus = _panelHeight == 0 || !_mapTouched;
    // 새 높이로 지도 여백을 다시 잡아 Google 로고가 패널 위로 올라오게 합니다.
    setState(() => _panelHeight = height);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _holdMap();
      if (focus) await _focusPanelMarker();
    });
  }

  /// 여백만 바꾸면 지도가 한 번 튀므로, 밀린 만큼 되돌려 제자리에 보이게 합니다.
  Future<void> _holdMap() async {
    final controller = _controller;
    final shift = _mapShift;
    _mapShift = 0;
    if (!mounted || controller == null || shift == 0) return;
    try {
      await controller.moveCamera(CameraUpdate.scrollBy(0, -shift));
    } catch (error) {
      debugPrint('지도 위치 유지 실패: $error');
    }
  }

  /// 패널에 가려지지 않는 지도 한가운데에 고른 핀이 오도록 옮깁니다.
  Future<void> _focusPanelMarker() async {
    final controller = _controller;
    final panel = _panel;
    if (controller == null ||
        panel == null ||
        !_panelOpen ||
        _panelHeight == 0 ||
        _mapSize.isEmpty) {
      return;
    }
    // 이미 동네가 보일 만큼 확대해 뒀다면 그 배율을 유지합니다.
    final current = _viewModel.currentZoom;
    final zoom = current >= 15.5 && current <= 17 ? current : _placeZoom;
    final top = MediaQuery.paddingOf(context).top;
    final cameraY =
        (_mapPadding.top + _mapSize.height - _mapPadding.bottom) / 2;
    // 좌표는 핀 끝이라, 핀 몸통까지 가운데 오도록 조금 내립니다.
    final markerY = (top + _mapSize.height - _panelHeight) / 2 + 32;
    try {
      await controller.animateCamera(CameraUpdate.newCameraPosition(
          CameraPosition(
              target: cameraTargetBelow(
                  panel.marker.position, zoom, cameraY - markerY),
              zoom: zoom)));
    } catch (error) {
      debugPrint('장소로 이동 실패: $error');
    }
  }

  /// 장소를 보는 동안 숨기는 검색창·키워드·버튼입니다.
  /// [withList]면 저장한 장소 목록이 열려 있을 때도 숨깁니다.
  Widget _chrome(Widget child, {bool withList = false}) {
    // 지도가 뜨기 전에는 누를 수 있는 것이 없으므로 안내만 보여 줍니다.
    final hidden =
        _controller == null || _panelOpen || (withList && _listOpen);
    return IgnorePointer(
        ignoring: hidden,
        child: ExcludeFocus(
          excluding: hidden,
          child: ExcludeSemantics(
            excluding: hidden,
            child: AnimatedOpacity(
                opacity: hidden ? 0 : 1,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : TN.surfaceExit,
                child: child),
          ),
        ),
      );
  }

  late MapSampleViewModel _viewModel;
  GoogleMapController? _controller; // late를 추가하면 오류가 뜨고 삭제하면 해당 위치에 대한 결과가 뜸
  /// 검색 결과 시트가 처음 열릴 때의 높이(지도 대비)입니다.
  static const _searchSheetSize = .58;
  LatLngBounds? _region;
  final _searchFocus = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  final _placeSheetController = DraggableScrollableController();
  bool _listOpen = false;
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
    _tabs = context.read<AppTabController?>();
    final active = AppTabVisibility.maybeOf(context)?.active ?? true;
    if (active && !_wasActive && _hasLoadedMarkers) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshSavedPlaces();
      });
    }
    if (!active && (_panelOpen || _listOpen)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _closeOpenPanel();
        _removeList();
      });
    }
    _wasActive = active;

    // 검색 마커 클릭 처리
    _viewModel.onSearchMarkerTapped = (Marker marker) async {
      if (widget.initialPlace?.markerId == marker.markerId) {
        final lookup = _viewModel.findSavedPlace(marker);
        final proceed = await _showPlacePanel<bool>(
          marker,
          (close) => FutureBuilder<String?>(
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
                onAdd: () => close(true),
                actionLabel: snapshot.data == null ? '내 지도에 추가하기' : '저장한 장소 보기',
                isTemporary: snapshot.data == null,
                isSaved: snapshot.data != null,
              );
            },
          ),
        );
        if (!mounted) return;
        // 다른 핀을 눌러 바꿔 연 것이면 이 핀은 그대로 둡니다.
        if (proceed != true && _panelOpen) return;
        setState(() => _initialPlaceDismissed = true);
        if (proceed != true) return;
        if (await _showExistingPlace(marker)) return;
      }
      if (!mounted) return;
      var confirmed = true;
      if (widget.initialPlace?.markerId != marker.markerId) {
        // 창은 바로 열고, 저장 여부는 확인되는 대로 표시합니다.
        final lookup = _viewModel.findSavedPlace(marker);
        final metadata = _viewModel.searchPlaceMetadata[marker.markerId.value];
        confirmed = await _showPlacePanel<bool>(
              marker,
              (close) => FutureBuilder<String?>(
                future: lookup,
                builder: (_, snapshot) {
                  final done = snapshot.connectionState == ConnectionState.done;
                  final saved = done && snapshot.data != null;
                  return SelectedLocationSheet(
                    marker: marker,
                    metadata: metadata,
                    currentLocation: _viewModel.currentLocation,
                    checkingSaved: !done,
                    isSaved: done && !snapshot.hasError ? saved : null,
                    actionLabel: saved ? '저장한 장소 보기' : null,
                    onAdd: () => close(true),
                  );
                },
              ),
            ) ??
            false;
        if (!mounted || !confirmed) return;
        // 이미 저장한 장소면 다시 추가하지 않고 저장한 장소를 보여 줍니다.
        if (await _showExistingPlace(marker)) return;
      }
      if (!mounted) return;
      if (widget.initialPlace?.markerId == marker.markerId) {
        setState(() => _initialPlaceDismissed = true);
      }
      if (!confirmed) return;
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
            await _showExistingPlace(marker, notify: true)) {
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
        _exitSearch();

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
              CameraUpdate.newLatLngBounds(bounds, 40.0),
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
              CameraUpdate.newLatLngBounds(bounds, 40.0),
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

      // 결과 시트에 맞춘 지도 여백이 적용된 다음 이동합니다.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      moveCamera();
    };
  }

  @override
  void dispose() {
    _panel?.finish();
    if (_ownsOverlay) _tabs?.forgetOverlay();
    _panelSlide.dispose();
    _panelMotion.dispose();
    // dispose 단계에서는 비활성화된 context로 Provider를 조회하지 않습니다.
    _searchController.dispose();
    _searchFocus.dispose();
    _placeSheetController.dispose();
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
    _searchFocus.addListener(() {
      if (!mounted) return;
      setState(() {
        if (_searchFocus.hasFocus) _listOpen = false;
      });
    });
    _panelMotion = AnimationController(
        vsync: this,
        duration: TN.surfaceEnter,
        reverseDuration: TN.surfaceExit);
    _panelSlide = CurvedAnimation(
        parent: _panelMotion,
        curve: TN.enterCurve,
        reverseCurve: Curves.easeInCubic);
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

        var deleted = false;
        await _showPlacePanel<void>(
          marker,
          (_) => MarkerInfoBottomSheet(
              marker: marker,
              keyword: keyword.isNotEmpty ? keyword : '',
              listId: selectedListId ?? 'default_list_id',
              onSave: (marker, keyword, address) async {
                // 저장 처리
              },
              onDelete: (m) {
                deleted = true;
              },
              onBookmark: (m) {
                // 북마크 처리
              },
              navigateToMarkerDetailPage: (_, m, handoff) async {
                await Navigator.push(
                  context,
                  AppPageRoute(
                    builder: (_) => MarkerDetailView(
                      marker: m,
                      keyword: keyword,
                      handoff: handoff,
                    ),
                  ),
                );
                if (mounted) await _refreshSavedPlaces();
              },
          ),
        );
        // 바뀐 게 없으면 다시 불러오지 않아 보던 지도가 그대로 남습니다.
        if (mounted && deleted) await _refreshSavedPlaces();
      };

      viewModel.onRouteGroupTapped = _chooseRoutePlace;

      if (!_markerCallbacksReady.isCompleted) _markerCallbacksReady.complete();
      final initialMarkerId = (widget).initialMarkerId;
      if (initialMarkerId != null) {
        await viewModel.onMarkerTapped(initialMarkerId);
      }
    });
  }

  /// [notify]는 사용자가 저장을 시도했는데 이미 있던 경우에만 켭니다.
  Future<bool> _showExistingPlace(Marker place, {bool notify = false}) async {
    try {
      final id = await _viewModel.findSavedPlace(place);
      if (!mounted) return true;
      if (id == null) return false;
      await _viewModel.loadMarkers();
      if (!mounted) return true;
      if (notify) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('이미 내 지도에 저장된 장소예요.'));
      }
      if (widget.initialPlace?.markerId == place.markerId) {
        setState(() => _initialPlaceSaved = true);
      }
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
    _exitSearch();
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
    if (vm.selectedListId != null) _clearList();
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
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => MapTripListSheet(
        lists: userLists,
        selectedListId: viewModel.selectedListId,
        onSelect: (listId) {
          Navigator.pop(sheetContext);
          showMarkersForSelectedList(listId);
        },
        onReset: () {
          Navigator.pop(sheetContext);
          _clearList();
        },
      ),
    );
  }

  Future<void> showMarkersForSelectedList(String listId) async {
    if (!mounted) return;
    final viewModel = context.read<MapSampleViewModel>();
    viewModel.setSelectedListId(listId);
    setState(() {
      _filterLoading = true;
      _listOpen = false;
      _mapTouched = false;
    });
    var failed = false;
    try {
      if (viewModel.selectedListName == null) await viewModel.getUserLists();
      await viewModel.loadMarkersForList(listId);
    } catch (error) {
      debugPrint('리스트 장소 조회 실패: $error');
      failed = true;
    } finally {
      if (mounted) setState(() => _filterLoading = false);
    }
    // 불러오는 사이에 리스트를 풀었거나 다른 리스트를 골랐습니다.
    if (!mounted || viewModel.selectedListId != listId) return;
    if (failed || viewModel.orderedMarkers.isEmpty) {
      _clearList();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(failed
            ? appSnackBar('리스트를 불러오지 못했어요. 연결을 확인해 주세요.',
                actionLabel: '다시 시도',
                onAction: () => showMarkersForSelectedList(listId))
            : appSnackBar('이 리스트에 담긴 장소가 없어요'));
      return;
    }
    await _fitRoute();
  }

  bool get _searchMode =>
      _searchFocus.hasFocus ||
      _searchController.text.trim().isNotEmpty ||
      _viewModel.searchResults.isNotEmpty ||
      _viewModel.searching;

  void _submitSearch(String query) {
    _searchFocus.unfocus();
    _viewModel.onSearchSubmitted(query);
  }

  void _exitSearch() {
    _searchController.clear();
    _searchFocus.unfocus();
    _viewModel.clearSearchResults();
    if (mounted) setState(() {});
  }

  void _openList() {
    HapticFeedback.selectionClick();
    setState(() {
      _listOpen = true;
      _mapTouched = false;
    });
    // 방문 순서를 정할 때는 시트 위로 전체 동선이 보이게 맞춥니다.
    if (_viewModel.selectedListId != null) unawaited(_fitRoute());
  }

  /// 목록을 아래로 내린 뒤 닫습니다. 끝까지 내려오면 [_removeList]가 불려요.
  void _closeList() {
    if (!_listOpen) return;
    if (!_placeSheetController.isAttached ||
        MediaQuery.disableAnimationsOf(context)) {
      _removeList();
      return;
    }
    unawaited(_placeSheetController.animateTo(0,
        duration: TN.surfaceExit, curve: Curves.easeInCubic));
  }

  void _removeList() {
    if (!mounted || !_listOpen) return;
    setState(() => _listOpen = false);
    // 지도를 직접 움직였으면 보던 자리를 그대로 둡니다.
    if (_viewModel.selectedListId != null && !_mapTouched) {
      unawaited(_fitRoute());
    }
  }

  /// 리스트를 풀고 전체 장소로 돌아갑니다.
  void _clearList() {
    _viewModel.clearPolylines();
    _viewModel.setSelectedListId(null);
    _viewModel.showAllMarkers();
    if (mounted) setState(() => _listOpen = false);
  }

  /// 리스트의 장소가 모두 보이게 지도를 맞춥니다.
  Future<void> _fitRoute() async {
    // 시트에 맞춘 지도 여백이 적용된 다음 움직입니다.
    await WidgetsBinding.instance.endOfFrame;
    final controller = _controller;
    final points = [
      for (final marker in _viewModel.orderedMarkers) marker.position
    ];
    if (!mounted || controller == null || points.isEmpty || _panelOpen) return;
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final point in points) {
      south = math.min(south, point.latitude);
      north = math.max(north, point.latitude);
      west = math.min(west, point.longitude);
      east = math.max(east, point.longitude);
    }
    // 한 곳뿐이거나 모두 가까우면 지나치게 확대되지 않게 합니다.
    final small = north - south < .004 && east - west < .004;
    try {
      await controller.animateCamera(small
          ? CameraUpdate.newLatLngZoom(
              LatLng((south + north) / 2, (west + east) / 2), 15)
          : CameraUpdate.newLatLngBounds(
              LatLngBounds(
                  southwest: LatLng(south, west),
                  northeast: LatLng(north, east)),
              40));
    } catch (error) {
      debugPrint('리스트로 이동 실패: $error');
    }
  }

  Future<void> _saveOrder(Future<void> Function() save) async {
    HapticFeedback.lightImpact();
    try {
      await save();
    } catch (error) {
      debugPrint('방문 순서 저장 실패: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(appSnackBar('순서를 저장하지 못해 이전 순서로 되돌렸어요.'));
    }
  }

  void _sortNearest(MapSampleViewModel vm, String listId) {
    final before = List<Marker>.of(vm.orderedMarkers);
    final order =
        nearestOrder([for (final marker in before) marker.position]);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (order.indexed.every((item) => item.$1 == item.$2)) {
      messenger.showSnackBar(appSnackBar('이미 가까운 순서예요.'));
      return;
    }
    unawaited(_saveOrder(() => vm.saveMarkerOrder(
        [for (final index in order) before[index]], listId)));
    messenger.showSnackBar(appSnackBar('가까운 순으로 정리했어요.',
        actionLabel: '되돌리기', onAction: () {
      // 그사이 다른 리스트를 골랐으면 되돌릴 대상이 없습니다.
      if (!mounted || vm.selectedListId != listId) return;
      unawaited(_saveOrder(() => vm.saveMarkerOrder(before, listId)));
    }));
  }

  Widget _routeOrder(MapSampleViewModel vm, String listId,
      ScrollController controller, double bottomInset) {
    final markers = vm.orderedMarkers;
    return RouteOrderSheet(
      controller: controller,
      loading: _filterLoading,
      bottomInset: bottomInset,
      places: [
        for (var i = 0; i < markers.length; i++)
          RouteOrderPlace(
              id: markers[i].markerId.value,
              keyword: vm.getKeywordByMarkerId(markers[i].markerId.value),
              load: () => vm.placeText(markers[i]),
              metersToNext: i == markers.length - 1
                  ? null
                  : straightMeters(
                      markers[i].position, markers[i + 1].position)),
      ],
      onReorder: (from, to) =>
          _saveOrder(() => vm.reorderMarkers(from, to, listId)),
      onSortNearest: () => _sortNearest(vm, listId),
      onPlace: (id) => vm.onMarkerTapped(MarkerId(id)),
      onClose: _closeList,
    );
  }

  /// 번호가 함께 적힌 핀을 누르면 어느 장소를 볼지 고릅니다.
  Future<void> _chooseRoutePlace(List<Marker> places) async {
    if (!mounted) return;
    final vm = _viewModel;
    final order = [for (final marker in vm.orderedMarkers) marker.markerId];
    _searchFocus.unfocus();
    final id = await showAppSheet<String>(
      context: context,
      builder: (sheetContext) => RouteGroupSheet(
        places: [
          for (final marker in places)
            RouteGroupPlace(
                id: marker.markerId.value,
                number: order.indexOf(marker.markerId) + 1,
                keyword: vm.getKeywordByMarkerId(marker.markerId.value),
                isOwn: vm.isOwnPlace(marker.markerId.value),
                load: () => vm.placeText(marker)),
        ],
        onSelect: (id) => Navigator.pop(sheetContext, id),
      ),
    );
    if (id != null && mounted) await vm.onMarkerTapped(MarkerId(id));
  }

  /// 지금 보고 있는 리스트입니다. ✕를 누르면 전체 장소로 돌아갑니다.
  Widget _listPill(MapSampleViewModel vm) => Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Material(
            color: TN.primary,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 14),
              const Icon(Icons.route_outlined, size: 18, color: Colors.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(vm.selectedListName ?? '여행 리스트',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
              ),
              IconButton(
                  tooltip: '리스트 해제하고 전체 장소 보기',
                  onPressed: _clearList,
                  style: IconButton.styleFrom(
                      minimumSize: const Size.square(44),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  icon: const Icon(Icons.close_rounded,
                      size: 18, color: Colors.white)),
            ]),
          ),
        ),
      );

  /// 저장한 장소가 화면 밖에만 있을 때 지도 중심에서 가장 가까운 곳으로 옮깁니다.
  Future<void> _showNearestPlace(MapSampleViewModel vm) async {
    final center = vm.currentCameraPosition.target;
    LatLng? nearest;
    var best = double.infinity;
    for (final marker in vm.visiblePlaces) {
      final meters = straightMeters(center, marker.position);
      if (meters < best) {
        best = meters;
        nearest = marker.position;
      }
    }
    if (nearest == null) return;
    try {
      await _controller?.animateCamera(CameraUpdate.newLatLngZoom(nearest, 15));
    } catch (error) {
      debugPrint('가까운 장소로 이동 실패: $error');
    }
  }

  List<Marker> _placesOnScreen(MapSampleViewModel vm) {
    final region = _region;
    return [
      for (final marker in vm.visiblePlaces)
        if (region == null || region.contains(marker.position)) marker
    ];
  }

  /// 검색 중이거나 장소를 보는 동안 탭 바를 숨기고, 뒤로 가기로 먼저 닫을 동작입니다.
  VoidCallback? get _overlayClose => _panelOpen
      ? _closeOpenPanel
      : _listOpen
          ? _closeList
          : _searchMode
              ? _exitSearch
              : null;

  bool get _ownsOverlay =>
      _tabs?.closeOverlay == _closeOpenPanel ||
      _tabs?.closeOverlay == _closeList ||
      _tabs?.closeOverlay == _exitSearch;

  void _syncOverlay() {
    if (!mounted || !(AppTabVisibility.maybeOf(context)?.active ?? false)) {
      return;
    }
    final close = _overlayClose;
    if (close != null || _ownsOverlay) _tabs?.setOverlay(close);
  }

  /// 목록에 쓸 지도 범위를 카메라가 멈출 때마다 다시 읽습니다.
  Future<void> _updateRegion() async {
    try {
      final region = await _controller?.getVisibleRegion();
      if (mounted && region != null) setState(() => _region = region);
    } catch (error) {
      debugPrint('지도 범위 확인 실패: $error');
    }
  }

  Future<void> _changeKeyword(MapSampleViewModel vm, String? keyword) async {
    if (_filterLoading) return;
    setState(() => _filterLoading = true);
    try {
      if (keyword == null) {
        for (final key in vm.activeKeywords.toList()) {
          await vm.toggleKeyword(key);
        }
      } else {
        await vm.toggleKeyword(keyword);
      }
    } finally {
      if (mounted) setState(() => _filterLoading = false);
    }
  }

  Widget _keywordChips(MapSampleViewModel vm) {
    // 필터 시트에서 고른 키워드는 기본 네 개에 없어도 함께 보여 줍니다.
    final keywords = {'카페', '음식점', '호텔', '관광명소', ...vm.activeKeywords};
    return TNChipRow(children: [
      ScreenGuideTarget(
        guide: FeatureGuide.keywords,
        onTry: _showKeywordFilter,
        child: Tooltip(
          message: '장소 필터',
          child: Semantics(
            button: true,
            child: Material(
              color: TN.surface,
              shape: const StadiumBorder(side: TN.hairline),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _showKeywordFilter,
                child: const SizedBox(
                    width: 44,
                    height: 36,
                    child: Icon(Icons.tune_rounded,
                        size: 18, color: TN.onSurfaceVariant)),
              ),
            ),
          ),
        ),
      ),
      TNChip(
          label: '전체',
          selected: vm.activeKeywords.isEmpty,
          onTap: () => _changeKeyword(vm, null)),
      for (final keyword in keywords)
        TNChip(
            label: mapKeywordLabel(keyword),
            icon: mapKeywordIcons[keyword],
            selected: vm.activeKeywords.contains(keyword),
            onTap: () => _changeKeyword(vm, keyword)),
    ]);
  }

  Widget _mapButtons(MapSampleViewModel vm) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        MapRoundButton(
            icon: Icons.info_outline_rounded,
            tooltip: '지도 장소 안내',
            onPressed: _showMapPlaceInfo),
        const SizedBox(height: 8),
        MapRoundButton(
            icon: Icons.layers_outlined,
            tooltip: '지도 레이어',
            dot: vm.hasHiddenLayers,
            onPressed: _showLayers),
        const SizedBox(height: 8),
        ScreenGuideTarget(
          guide: FeatureGuide.routeOrder,
          description:
              '이 버튼에서 여행 리스트를 골라 보세요. 지도에 방문 순서대로 번호 핀이 나오고, 방문 순서 버튼을 누르면 장소를 길게 눌러 순서를 바꿀 수 있어요.',
          onTry: () => showUserLists(context, fromGuide: true),
          child: MapRoundButton(
              icon: Icons.route_outlined,
              tooltip: '여행 리스트 선택',
              onPressed: () => showUserLists(context)),
        ),
        const SizedBox(height: 8),
        MapRoundButton(
            icon: Icons.my_location_rounded,
            tooltip: '현재 위치',
            color: TN.primary,
            onPressed: _goToMyLocation),
      ]);

  bool _findingMe = false;

  /// 누를 때마다 현재 위치를 새로 찾습니다.
  Future<void> _goToMyLocation() async {
    if (_findingMe) return;
    _findingMe = true;
    try {
      if (await ensureLocation(context) != LocationStatus.ready || !mounted) {
        return;
      }
      showAppSnack(context, '현재 위치를 찾고 있어요.');
      final found = await _viewModel.moveToMyLocation();
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (!found) {
        showAppSnack(context, '현재 위치를 찾지 못했어요. 잠시 후 다시 시도해 주세요.');
      }
    } finally {
      _findingMe = false;
    }
  }

  Widget _plannerButton() => DecoratedBox(
        decoration: const ShapeDecoration(shape: StadiumBorder(), shadows: [
          BoxShadow(
              color: Color(0x38003747), blurRadius: 16, offset: Offset(0, 6)),
        ]),
        child: FilledButton.icon(
          style: tnPrimaryButton().copyWith(
              shape: const WidgetStatePropertyAll(StadiumBorder()),
              padding: const WidgetStatePropertyAll(
                  EdgeInsets.fromLTRB(16, 0, 20, 0))),
          onPressed: () => Navigator.push(context,
              AppPageRoute(builder: (_) => const ChatRecommendationScreen())),
          icon: const Icon(Icons.auto_awesome_rounded, size: 22),
          label: const Text('AI 여행 플래너'),
        ),
      );

  /// 지금 화면에 보이는 저장한 장소 수를 알려 주고 목록을 여는 버튼입니다.
  Widget _listButton(MapSampleViewModel vm) {
    if (vm.selectedListId != null) {
      return MapListButton.route(
          count: _filterLoading ? null : vm.orderedMarkers.length,
          onPressed: _openList);
    }
    if (!_hasLoadedMarkers) {
      return MapListButton(count: null, onPressed: _openList);
    }
    final count = _placesOnScreen(vm).length;
    // 보여 줄 장소가 아예 없으면 목록을 열어 이유를 안내합니다.
    return count == 0 && vm.visiblePlaces.isNotEmpty
        ? MapListButton.nearest(onPressed: () => _showNearestPlace(vm))
        : MapListButton(count: count, onPressed: _openList);
  }

  Widget _savedPlaces(
      MapSampleViewModel vm, ScrollController controller, double bottomInset) {
    final hasPlaces = vm.visiblePlaces.isNotEmpty;
    final places = _placesOnScreen(vm);
    final center = vm.currentCameraPosition.target;
    final distance = {
      for (final marker in places)
        marker.markerId: straightMeters(center, marker.position)
    };
    places.sort(
        (a, b) => distance[a.markerId]!.compareTo(distance[b.markerId]!));
    final filtered = vm.activeKeywords.isNotEmpty || vm.hasHiddenLayers;
    return MapListSheet(
      controller: controller,
      title: '저장한 장소',
      count: _hasLoadedMarkers ? places.length : null,
      caption: '현재 화면 기준 · 지도 중심에서 가까운 순',
      onClose: _closeList,
      bottomInset: bottomInset,
      slivers: [
        if (!_hasLoadedMarkers)
          const SliverToBoxAdapter(
              child: MapRowsSkeleton(label: '저장한 장소를 불러오는 중'))
        else if (places.isEmpty)
          SliverToBoxAdapter(
            child: hasPlaces
                ? const MapSheetNotice(
                    icon: Icons.zoom_out_map_rounded,
                    title: '이 화면에는 장소가 없어요',
                    message: '지도를 움직이거나 줄여 보세요')
                : filtered
                    ? const MapSheetNotice(
                        icon: Icons.tune_rounded,
                        title: '표시할 장소가 없어요',
                        message: '필터나 지도 레이어를 바꿔 보세요')
                    : const MapSheetNotice(
                        icon: Icons.place_outlined,
                        title: '표시할 장소가 없어요',
                        message: '가고 싶은 곳을 검색해 저장해 보세요'),
          )
        else
          SliverList.builder(
            itemCount: places.length,
            itemBuilder: (_, index) {
              final marker = places[index];
              final id = marker.markerId.value;
              return MapSavedPlaceRow(
                key: ValueKey(vm.placeTextKey(id)),
                keyword: vm.getKeywordByMarkerId(id),
                isOwn: vm.isOwnPlace(id),
                load: () => vm.placeText(marker),
                onTap: () => vm.onMarkerTapped(marker.markerId),
              );
            },
          ),
      ],
    );
  }

  Widget _searchPlaces(
      MapSampleViewModel vm, ScrollController controller, double bottomInset) {
    final location = vm.currentLocation;
    final origin = location ?? vm.searchOrigin;
    final results = List<Marker>.of(vm.searchResults);
    final distance = {
      if (origin != null)
        for (final marker in results)
          marker.markerId: straightMeters(origin, marker.position)
    };
    if (origin != null) {
      results.sort((a, b) =>
          distance[a.markerId]!.compareTo(distance[b.markerId]!));
    }
    return MapListSheet(
      controller: controller,
      title: '검색 결과',
      count: vm.searching && results.isEmpty ? null : results.length,
      countSuffix: '개',
      caption: results.isEmpty
          ? ''
          : location != null
              ? '가까운 순'
              : '지도 중심에서 가까운 순',
      bottomInset: bottomInset,
      slivers: [
        SliverToBoxAdapter(
          child: results.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: TNCard(children: [
                    for (final marker in results)
                      _searchRow(vm, marker,
                          location == null ? null : distance[marker.markerId]),
                  ]),
                )
              : vm.searching
                  ? const MapRowsSkeleton(label: '장소를 검색하는 중', count: 4)
                  : vm.searchFailed
                      ? const MapSheetNotice(
                          icon: Icons.wifi_off_rounded,
                          title: '검색하지 못했어요',
                          message: '연결을 확인하고 다시 검색해 주세요')
                      : const MapSheetNotice(
                          icon: Icons.search_off_rounded,
                          title: '검색 결과가 없어요',
                          message: '다른 이름이나 주소로 검색해 보세요'),
        ),
      ],
    );
  }

  Widget _searchRow(MapSampleViewModel vm, Marker marker, double? meters) {
    final id = marker.markerId.value;
    final place = vm.searchPlaceMetadata[id];
    final label = (place?['primaryTypeDisplayName'] as Map?)?['text']?.toString();
    final keyword = place == null
        ? vm.getKeywordByMarkerId(id)
        : placeKeywordFromGoogle(
            (place['types'] as List? ?? const []).whereType<String>(), label);
    final known = canonicalPlaceKeyword(keyword);
    return MapPlaceRow(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      icon: placeKeywordIcon(known),
      tone: mapKeywordTone(known),
      title: marker.infoWindow.title ?? '이름 없는 장소',
      subtitle: [
        if (marker.infoWindow.snippet?.trim().isNotEmpty ?? false)
          marker.infoWindow.snippet!.trim(),
        if (meters != null) distanceLabel(meters),
      ].join(' · '),
      trailing: known == null ? null : TNTag(mapKeywordLabel(known)),
      // 카메라는 장소 패널이 열리면서 옮깁니다.
      onTap: () => _viewModel.onMarkerTapped(marker.markerId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MapSampleViewModel>();
    final searchResults = vm.searchResults;
    final searchMode = _searchMode;
    if (_tabs != null && _tabs!.closeOverlay != _overlayClose) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncOverlay());
    }
    // extendBody인 탭 셸은 겹쳐진 탐색 메뉴 높이를 MediaQuery의
    // bottom padding으로 전달합니다. 내부 Scaffold가 이를 제거하기 전에 보관합니다.
    final inTabs = AppTabVisibility.maybeOf(context) != null;
    final tabClearance = MediaQuery.paddingOf(context).bottom;
    // 단독 지도에서는 뒤로 가기로 패널부터 닫습니다. 탭 안에서는 탭 셸이 맡아요.
    return PopScope(
      canPop: inTabs || _overlayClose == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !inTabs) _overlayClose?.call();
      },
      child: Scaffold(
      extendBody: true,
      backgroundColor: Colors.white,
      // 지도는 메뉴 뒤까지 펼치고 시트 높이에 맞춰 버튼을 배치합니다.
      bottomNavigationBar: inTabs
          ? null
          : HideableTabBar(
              hidden: _overlayClose != null,
              child: const TripNestNavigation(currentRoute: '/map')),
      body: LayoutBuilder(
          builder: (context, mapConstraints) {
            final navigationClearance =
                inTabs ? tabClearance : MediaQuery.paddingOf(context).bottom;
            final panel = _panel;
            final view = View.of(context);
            _mapSize = mapConstraints.biggest;
            final safeBottom = view.viewPadding.bottom / view.devicePixelRatio;
            // 아래 버튼과 시트만큼 비워 지도 중심과 Google 로고가 보이게 합니다.
            // 저장한 장소 목록을 여닫을 때는 여백을 그대로 둬 지도가 움직이지 않아요.
            // 장소 패널이 열리면 패널 높이만큼 비우고, 높이를 재는 동안은 그대로 둡니다.
            final oldPadding = _mapPadding;
            final forPanel = _panelOpen || _panelPadded;
            _panelPadded = _panelOpen;
            _mapPadding = EdgeInsets.only(
                top: MediaQuery.paddingOf(context).top +
                    (searchResults.isEmpty ? 116 : 72),
                bottom: _panelOpen
                    ? (_panelHeight > 0 ? _panelHeight : oldPadding.bottom)
                    : searchResults.isNotEmpty
                        ? mapConstraints.maxHeight * _searchSheetSize
                        : _listOpen && vm.selectedListId != null
                            ? mapConstraints.maxHeight * .5
                            : navigationClearance + 72);
            if (forPanel && _mapPadding != oldPadding) {
              _mapShift += (_mapPadding.bottom -
                      oldPadding.bottom -
                      _mapPadding.top +
                      oldPadding.top) /
                  2;
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => _holdMap());
            }
            return Stack(
                children: [
                  Consumer<MapSampleViewModel>(
                    builder: (context, viewModel, child) {
                      return Listener(
                        onPointerDown: (_) => _mapTouched = true,
                        child: GoogleMap(
                        style: viewModel.mapStyle,
                        padding: _mapPadding,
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
                            viewModel.onSearchMarkerTapped
                                ?.call(widget.initialPlace!);
                          }
                          if (widget.initialListId != null && mounted) {
                            unawaited(showMarkersForSelectedList(
                                widget.initialListId!));
                          }
                          // 지도가 준비되기 전에 패널이 먼저 열렸을 수 있습니다.
                          if (mounted) await _focusPanelMarker();
                          if (mounted) await _updateRegion();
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
                        // 약관과 권한을 확인하고 위치를 찾은 뒤에만 내 위치를 표시합니다.
                        myLocationEnabled: viewModel.currentLocation != null,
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
                            // 보고 있는 장소는 아래에서 큰 핀으로 한 번만 그립니다.
                            .where((marker) =>
                                !_panelOpen ||
                                marker.markerId != panel?.marker.markerId)
                            .followedBy([
                              if (_panelOpen && panel != null)
                                panel.marker.copyWith(
                                  iconParam: panel.icon,
                                  anchorParam: panel.anchor,
                                  zIndexIntParam: 10,
                                  onTapParam: _focusPanelMarker,
                                ),
                            ])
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
                              color: TN.primary,
                              width: 5,
                            ),
                        },
                        // 장소를 보는 중에 빈 지도를 누르면 패널을 닫습니다.
                        onTap: (_) => _panelOpen
                            ? _closeOpenPanel()
                            : _listOpen
                                ? _closeList()
                                : _searchFocus.unfocus(),
                        onCameraMove: (position) {
                          viewModel.onCameraMove(position);
                        },
                        onCameraIdle: () {
                          viewModel.onCameraIdle();
                          _updateRegion();
                        },
                      ));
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
                      !_panelOpen &&
                      _filterLoading)
                    Positioned(
                        top: MediaQuery.paddingOf(context).top + 116,
                        left: 20,
                        right: 20,
                        child: IgnorePointer(
                            child: Center(
                                child: Chip(
                          backgroundColor: TN.surface,
                          shape: const StadiumBorder(),
                          side: TN.hairline,
                          labelStyle: TN.labelMd,
                          avatar: const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: TN.primary)),
                          label: const Text('선택한 장소 불러오는 중…'),
                        )))),
                  // 검색창과 키워드
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 12,
                    left: 0,
                    right: 0,
                    child: _chrome(Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(children: [
                          if (searchMode) ...[
                            MapRoundButton(
                                icon: Icons.arrow_back_ios_new_rounded,
                                tooltip: '검색 닫기',
                                size: 48,
                                onPressed: _exitSearch),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: MapSearchField(
                                controller: _searchController,
                                focusNode: _searchFocus,
                                active: searchMode,
                                onSubmitted: _submitSearch,
                                onClear: () {
                                  _searchController.clear();
                                  vm.clearSearchResults();
                                  _searchFocus.requestFocus();
                                },
                                onChanged: (value) {
                                  if (value.trim().isEmpty) {
                                    vm.clearSearchResults();
                                  } else {
                                    vm.updateSearchResults(value);
                                  }
                                }),
                          ),
                          if (!searchMode) ...[
                            const SizedBox(width: 8),
                            MapRoundButton(
                                icon: Icons.bookmarks_outlined,
                                tooltip: '장소 관리',
                                size: 48,
                                onPressed: _openSavedPlaces),
                          ],
                        ]),
                      ),
                      if (!searchMode) ...[
                        const SizedBox(height: 12),
                        if (vm.selectedListId == null)
                          _keywordChips(vm)
                        else
                          _listPill(vm),
                      ],
                    ])),
                  ),
                  if (!searchMode)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 138,
                      right: 20,
                      child: _chrome(_mapButtons(vm), withList: true),
                    ),
                  if (!searchMode)
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: navigationClearance + 16,
                      child: _chrome(
                          // 글자가 커서 한 줄에 안 들어가면 두 줄로 나눕니다.
                          OverflowBar(
                              alignment: MainAxisAlignment.spaceBetween,
                              overflowAlignment: OverflowBarAlignment.end,
                              spacing: 8,
                              overflowSpacing: 8,
                              children: [_plannerButton(), _listButton(vm)]),
                          withList: true),
                    ),
                  if (_listOpen && !searchMode && !_panelOpen)
                    MapListReveal(
                      child: NotificationListener<
                          DraggableScrollableNotification>(
                        onNotification: (notification) {
                          if (notification.extent <= .02) {
                            WidgetsBinding.instance
                                .addPostFrameCallback((_) => _removeList());
                          }
                          return false;
                        },
                        child: DraggableScrollableSheet(
                          controller: _placeSheetController,
                          initialChildSize: .5,
                          minChildSize: 0,
                          maxChildSize: .85,
                          snap: true,
                          snapSizes: const [.5],
                          builder: (context, scrollController) =>
                              vm.selectedListId == null
                                  ? _savedPlaces(
                                      vm, scrollController, safeBottom + 16)
                                  : _routeOrder(vm, vm.selectedListId!,
                                      scrollController, safeBottom + 16),
                        ),
                      ),
                    ),
                  if (searchMode &&
                      (searchResults.isNotEmpty ||
                          vm.searching ||
                          vm.searchDone))
                    Visibility(
                      visible: !_panelOpen,
                      maintainState: true,
                      child: DraggableScrollableSheet(
                        initialChildSize: _searchSheetSize,
                        minChildSize: .2,
                        maxChildSize: .85,
                        snap: true,
                        snapSizes: const [_searchSheetSize],
                        builder: (context, scrollController) =>
                            _searchPlaces(vm, scrollController, safeBottom + 16),
                      ),
                    ),
                  if (panel != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: MapPlacePanel(
                        session: panel,
                        animation: _panelSlide,
                        maxHeight: mapConstraints.maxHeight * .6,
                        bottomInset:
                            safeBottom,
                        onClose: () => _closePanel(panel),
                        onHeight: _onPanelHeight,
                        child: KeyedSubtree(
                            key: ObjectKey(panel), child: panel.child),
                      ),
                    ),
                ],
              );
          }),
    ));
  }
}

// MarkerInfoBottomSheet 위젯 리디자인
class MarkerInfoBottomSheet extends StatefulWidget {
  final Marker marker;
  final Future<void> Function(Marker, String, String) onSave;
  final Function(Marker) onDelete;
  final Function(Marker) onBookmark;
  final String keyword;
  final Function(BuildContext, Marker, PlaceDetailHandoff)
      navigateToMarkerDetailPage;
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
      if (success) {
        widget.onDelete(widget.marker);
        PlaceSheetScope.close(context);
      }
    } finally {
      if (mounted) setState(() => _managing = false);
    }
  }

  void _openDetail(PlacePreviewData data) {
    // 시트를 닫으면 사진이 사라지므로, 상세 화면이 이어서 쓸 것을 먼저 챙깁니다.
    final handoff = PlaceDetailHandoff(details: data.place, photos: {
      for (final photo in data.photos)
        if (DisplayedPlacePhotos.shared.find(photo.reference)
            case final shown?)
          photo.reference: shown,
    });
    PlaceSheetScope.close(context);
    widget.navigateToMarkerDetailPage(context, widget.marker, handoff);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MapSampleViewModel>();
    final listName = vm.selectedListName;
    final shared = vm.isSharedPlace(widget.marker.markerId.value);
    final hasAddress = _address.isNotEmpty && _address != '주소 정보가 없어요.';
    return PlacePreviewLoader(
      // 저장된 이름·주소를 불러온 뒤에 한 번만 조회합니다.
      query: _detailLoaded ? '$_title ${hasAddress ? _address : ''}' : '',
      builder: (context, data) => PlacePreviewLayout(
        title: _title,
        tags: [
          if (!_detailLoaded)
            const TNTag('장소 정보 확인 중', icon: Icons.hourglass_empty_rounded)
          else if (_isOwner)
            const TNTag('내가 저장한 장소',
                icon: Icons.bookmark_rounded, primary: true)
          else
            const TNTag('공유받은 장소', icon: Icons.people_outline_rounded),
        ],
        menu: _isOwner
            ? PopupMenuButton<String>(
                tooltip: '장소 더보기',
                enabled: !_managing,
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                shape: tnMenuTheme.shape,
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (value) {
                  if (value == 'delete') _deleteSavedPlace();
                },
                itemBuilder: (_) => [
                  tnMenuItem('delete', Icons.delete_outline_rounded, '장소 삭제',
                      destructive: true),
                ],
              )
            : null,
        // 종류는 사용자가 저장할 때 고른 키워드를 먼저 보여 줍니다.
        info: PlaceInfoLine(
            typeLabel: _keyword.isEmpty ? data.typeLabel : _keyword,
            rating: data.rating,
            reviewCount: data.reviewCount),
        photos: data.photos,
        photoIcon: placeKeywordIcon(_keyword),
        address: _address.isEmpty ? '주소 확인 중…' : _address,
        hours: data.hours,
        extra: [
          if (listName != null) ...[
            const SizedBox(height: 16),
            TNInner(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                TNLead(
                    shared
                        ? Icons.people_outline_rounded
                        : Icons.list_alt_rounded,
                    background: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(listName, style: TN.titleMd),
                      const SizedBox(height: 2),
                      Text(shared ? '함께 보는 여행 리스트' : '장소가 담긴 여행 리스트',
                          style: TN.bodySm),
                    ])),
              ]),
            ),
          ],
          if (!_isOwner && _detailLoaded) ...[
            const SizedBox(height: 12),
            const Text('원본 수정·삭제는 저장한 사람만 할 수 있어요.', style: TN.bodySm),
          ],
        ],
        footer: SizedBox(
          width: double.infinity,
          child: FilledButton(
              style: tnPrimaryButton(height: 52),
              onPressed: _managing ? null : () => _openDetail(data),
              child: const Text('장소 상세 보기')),
        ),
      ),
    );
  }
}
