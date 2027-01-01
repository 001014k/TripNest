import 'dart:async';
import '../common/visible_load_gate.dart';
import 'displayed_place_photos.dart';
import '../../services/places/address_photo_preview_service.dart';
import 'package:flutter/material.dart';
import 'attributed_place_photo.dart';
import 'photo_credit.dart';
import '../../design/app_design.dart';
import '../../design/app_springs.dart';
import '../../viewmodels/places/address_photo_preview_viewmodel.dart';

class AddressPhotoPreview extends StatefulWidget {
  final String address;
  final String? title;
  final double size;
  final Widget? child;
  final BoxFit fit;
  final bool enabled;
  final String? keyword;
  final double trailingInset;
  final AddressPhotoPreviewService? service;
  final VoidCallback? onReady;

  const AddressPhotoPreview({
    required this.address,
    required this.title,
    required this.size,
    this.child,
    this.keyword,
    this.trailingInset = 0,
    this.fit = BoxFit.cover,
    this.enabled = true,
    this.service,
    this.onReady,
    super.key,
  });

  @override
  State<AddressPhotoPreview> createState() => _AddressPhotoPreviewState();
}

class _AddressPhotoPreviewState extends State<AddressPhotoPreview>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => _vm != null;
  AddressPhotoPreviewViewModel? _vm;
  bool _reportedReady = false;

  Timer? _settle;

  /// 빠르게 넘기는 중에는 지나가는 사진을 요청하지 않고, 느려지면 불러옵니다.
  bool _scrollingFast() => Axis.values.any((axis) =>
      Scrollable.recommendDeferredLoadingForContext(context, axis: axis));

  void _start() {
    if (!widget.enabled || _vm != null) return;
    if (_scrollingFast()) {
      _settle ??= Timer(const Duration(milliseconds: 100), () {
        _settle = null;
        _updateUI();
      });
      return;
    }
    if ((widget.title?.trim().isEmpty ?? true) &&
        widget.address.trim().isEmpty) {
      _ready();
      return;
    }
    _vm = AddressPhotoPreviewViewModel(widget.address, widget.title,
        service: widget.service);
    _vm!.addListener(_updateUI);
    updateKeepAlive();
  }

  void _ready() {
    if (_reportedReady) return;
    _reportedReady = true;
    final callback = widget.onReady;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback?.call();
    });
    // 화면이 멈춰 있어도 바로 알리도록 다음 프레임을 요청합니다.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _updateUI() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant AddressPhotoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.address != widget.address ||
        oldWidget.title != widget.title) {
      _vm?.removeListener(_updateUI);
      _vm?.dispose();
      _vm = null;
      _reportedReady = false;
    }
  }

  @override
  void dispose() {
    _settle?.cancel();
    _vm?.removeListener(_updateUI);
    _vm?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return VisibleLoadGate(
        onVisible: () {},
        builder: (context, visible) =>
            LayoutBuilder(builder: (context, constraints) {
              final compact = constraints.maxWidth <
                  96 * MediaQuery.textScalerOf(context).scale(1);
              final hasCredit = PhotoCreditScope.maybeOf(context) != null;
              // 옆에 출처를 적을 자리가 없는 작은 칸은 아이콘만 보여 줍니다.
              if (compact && !hasCredit) {
                if (widget.enabled) _ready();
                return SizedBox(
                    height: widget.size,
                    child: IconButton(
                      tooltip: '장소 사진과 출처 보기',
                      icon: const Icon(Icons.photo_outlined),
                      onPressed: !widget.enabled
                          ? null
                          : () => showModalBottomSheet<void>(
                                context: context,
                                sheetAnimationStyle:
                                    AppSpring.sheetStyle(context),
                                isScrollControlled: true,
                                useSafeArea: true,
                                builder: (sheet) => SafeArea(
                                    child: SizedBox(
                                        height:
                                            MediaQuery.sizeOf(sheet).height *
                                                .7,
                                        child: Column(children: [
                                          ListTile(
                                              title: const Text('장소 사진'),
                                              trailing: IconButton(
                                                  tooltip: '닫기',
                                                  icon: const Icon(Icons.close),
                                                  onPressed: () =>
                                                      Navigator.pop(sheet))),
                                          Expanded(
                                              child: AddressPhotoPreview(
                                                  keyword: widget.keyword,
                                                  address: widget.address,
                                                  title: widget.title,
                                                  size: double.infinity,
                                                  service: widget.service)),
                                        ]))),
                              ),
                    ));
              }
              if (visible) _start();
              final vm = _vm;
              if (vm == null || vm.isLoading) {
                return _gradientPlaceholder();
              }

              if (vm.error != null || vm.photoUrl == null) {
                _ready();
                if (compact) return _gradientPlaceholder();
                return Stack(fit: StackFit.passthrough, children: [
                  _gradientPlaceholder(),
                  Positioned.fill(
                      child: Center(
                          child: IconButton(
                    tooltip: '사진 다시 불러오기',
                    icon: const Icon(Icons.refresh),
                    onPressed: () {
                      _reportedReady = false;
                      vm.refresh();
                    },
                  ))),
                ]);
              }

              return SizedBox(
                  height: widget.size,
                  child: Stack(
                    children: [
                      Positioned.fill(
                          child: AttributedPlacePhoto(
                        photo: vm.photo!,
                        shareKey: DisplayedPlacePhotos.placeKey(
                            widget.title, widget.address),
                        keyword: widget.keyword,
                        trailingInset: widget.trailingInset,
                        fit: widget.fit,
                        placeholder: _gradientPlaceholder(),
                        onReady: _ready,
                      )),
                      if (widget.child != null) widget.child!,
                    ],
                  ));
            }));
  }

  Widget _gradientPlaceholder() {
    return Container(
      width: double.infinity,
      height: widget.size,
      decoration: BoxDecoration(
        color: AppDesign.lightGray,
        borderRadius: BorderRadius.circular(AppDesign.radiusMedium),
      ),
      child: const Center(
        child:
            Icon(Icons.photo_outlined, color: AppDesign.subtleText, size: 30),
      ),
    );
  }
}
