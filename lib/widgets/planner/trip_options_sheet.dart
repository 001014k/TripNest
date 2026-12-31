import 'travel_region_field.dart';
import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../services/ai/planner_prompts.dart';

enum TripOptionsMode { nearby, stay, companion }

class TripOptionsSheet extends StatefulWidget {
  const TripOptionsSheet({super.key, required this.mode, required this.locate});
  final TripOptionsMode mode;
  final Future<String?> Function() locate;

  @override
  State<TripOptionsSheet> createState() => _TripOptionsSheetState();
}

class _TripOptionsSheetState extends State<TripOptionsSheet> {
  final _region = TextEditingController();
  final _selected = <String>{};
  final _extras = <String>{};
  String _space = '머물 숙소';
  String _companion = '';
  String _duration = '반나절';
  static const _minKm = 1, _maxKm = 10;
  int _radiusKm = 3;
  String get _radius => '${_radiusKm}km';
  String? _location;
  bool _locating = false;
  bool _locationFailed = false;
  bool _useLocation = false;

  bool get _nearby => widget.mode == TripOptionsMode.nearby;
  bool get _stay => widget.mode == TripOptionsMode.stay;
  bool get _valid =>
      !_locating &&
      (_useLocation ? _location != null : _region.text.trim().isNotEmpty) &&
      (_nearby || _stay ? _selected.isNotEmpty : _companion.isNotEmpty);

  String get _title => _nearby
      ? '주변에서 어디를 찾을까요?'
      : _stay
          ? '어떤 공간을 찾고 있나요?'
          : '누구와 함께 떠나세요?';
  String get _button => _nearby
      ? '주변 장소 추천받기'
      : _stay
          ? '원하는 공간 추천받기'
          : '함께할 여행 추천받기';
  @override
  void initState() {
    super.initState();
    // 시안처럼 근처 명소는 "현재 위치"가 기본이에요. 실패하면 지역 입력으로 넘어가요.
    if (_nearby) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _locate();
      });
    }
  }

  @override
  void dispose() {
    _region.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _useLocation = true;
      _locating = true;
      _locationFailed = false;
    });
    String? location;
    try {
      location = await widget.locate();
    } catch (_) {
      location = null;
    }
    if (!mounted) return;
    setState(() {
      _locating = false;
      _location = location;
      _locationFailed = location == null;
      if (location == null) _useLocation = false;
    });
  }

  void _submit() {
    if (!_valid) return;
    final region = _useLocation ? _location! : _region.text.trim();
    final String request;
    if (_nearby) {
      request = PlannerPrompts.nearby(region, _selected, _radius);
    } else if (_stay) {
      request = PlannerPrompts.stay(region, _space, _selected, _extras);
    } else {
      request =
          PlannerPrompts.companion(region, _companion, _duration, _extras);
    }
    Navigator.of(context).pop(request);
  }

  static const _chipIcons = {
    '산책·공원': Icons.park_outlined,
    '볼거리·문화': Icons.museum_outlined,
    '맛집': Icons.restaurant_outlined,
    '카페': Icons.local_cafe_outlined,
  };

  Widget _label(String text, {bool multiple = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      fontWeight: FontWeight.w600,
                      color: TN.onSurface))),
          if (multiple) const Text('복수 선택', style: TN.labelMd),
        ]),
      );

  Widget _chip(String value, bool selected, VoidCallback onTap) {
    final icon = _chipIcons[value];
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? TN.primary : Colors.white,
        shape: StadiumBorder(
            side: BorderSide(
                color: selected ? TN.primary : TN.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          // alignment 없이 최소 높이만 줘야 칩이 글자 길이만큼만 커져요.
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (selected && icon != null) ...[
                Icon(icon, size: 18, color: Colors.white),
                const SizedBox(width: 4),
              ],
              Text(value,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: selected ? Colors.white : TN.onSurfaceVariant)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _choices(String label, List<String> values,
          bool Function(String) selected, void Function(String) toggle,
          {bool multiple = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(label, multiple: multiple),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: values
                .map((value) => _chip(value, selected(value),
                    () => setState(() => toggle(value))))
                .toList(),
          ),
        ]),
      );

  /// 두 가지 중 하나를 고르는 회색 바입니다.
  Widget _segment(List<(String, IconData?)> options, int selected,
          ValueChanged<int> onSelect) =>
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Row(children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: Material(
                  color: i == selected ? Colors.white : Colors.transparent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                      side: i == selected
                          ? TN.hairline
                          : BorderSide.none),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onSelect(i),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 36),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (options[i].$2 != null) ...[
                          Icon(options[i].$2,
                              size: 18,
                              color: i == selected
                                  ? TN.onSurface
                                  : TN.onSurfaceVariant),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(options[i].$1,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: i == selected
                                      ? TN.onSurface
                                      : TN.onSurfaceVariant)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );

  void _toggle(Set<String> values, String value) {
    if (!values.add(value)) values.remove(value);
  }

  Widget _locationStatus() {
    if (_locating) {
      return const Row(children: [
        SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: TN.primary)),
        SizedBox(width: 6),
        Text('위치 확인 중…', style: TN.bodySm),
      ]);
    }
    if (_useLocation && _location != null) {
      return const Row(children: [
        Icon(Icons.check_circle, size: 14, color: TN.primary),
        SizedBox(width: 4),
        Text('현재 위치 선택됨',
            style: TextStyle(fontSize: 12, height: 17 / 12, color: TN.primary)),
      ]);
    }
    if (_locationFailed) {
      return const Text(
          '위치를 확인하지 못했어요. 지역을 직접 입력하거나 위치 설정을 확인 후 다시 시도해 주세요.',
          style: TextStyle(fontSize: 12, height: 17 / 12, color: TN.error));
    }
    return const SizedBox.shrink();
  }

  Widget _radiusSlider() => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('검색 반경',
                    style: TextStyle(
                        fontSize: 13,
                        height: 18 / 13,
                        fontWeight: FontWeight.w600,
                        color: TN.onSurface))),
            Text('반경 $_radius', style: TN.monoMd(color: TN.primary)),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: 28,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                trackShape: const _FullWidthTrack(),
                activeTrackColor: TN.primary,
                inactiveTrackColor: const Color(0xFFE8E8E9),
                thumbColor: Colors.white,
                overlayColor: TN.primary.withValues(alpha: .08),
                overlayShape:
                    const RoundSliderOverlayShape(overlayRadius: 18),
                activeTickMarkColor: Colors.transparent,
                inactiveTickMarkColor: Colors.transparent,
                thumbShape: const _RingThumb(),
              ),
              child: Slider(
                value: _radiusKm.toDouble(),
                min: _minKm.toDouble(),
                max: _maxKm.toDouble(),
                divisions: _maxKm - _minKm,
                semanticFormatterCallback: (v) => '반경 ${v.round()}km',
                onChanged: (v) => setState(() => _radiusKm = v.round()),
              ),
            ),
          ),
          const SizedBox(height: 4),
          // 트랙 위 실제 위치에 맞춰 1 · 5 · 10km를 표시해요.
          LayoutBuilder(builder: (context, box) {
            double at(int km) =>
                box.maxWidth * (km - _minKm) / (_maxKm - _minKm);
            return SizedBox(
              height: 18,
              child: Stack(clipBehavior: Clip.none, children: [
                const Positioned(left: 0, child: Text('1km', style: TN.bodySm)),
                Positioned(
                    left: at(5) - 24,
                    width: 48,
                    child: const Text('5km',
                        textAlign: TextAlign.center, style: TN.bodySm)),
                const Positioned(
                    right: 0, child: Text('10km', style: TN.bodySm)),
              ]),
            );
          }),
        ]),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // 시안의 손잡이(36×4)와 머리말 간격입니다.
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            decoration: BoxDecoration(
                color: TN.outlineVariant,
                borderRadius: BorderRadius.circular(2)),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_title, style: TN.headlineMd),
                            const SizedBox(height: 4),
                            const Text('원하는 조건을 고르면 맞춤 추천을 받을 수 있어요.',
                                style: TN.bodyMd),
                          ]),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                        tooltip: '닫기',
                        style: IconButton.styleFrom(
                            backgroundColor: TN.surfaceContainerLow,
                            foregroundColor: TN.onSurface),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, size: 20)),
                  ]),
                  const SizedBox(height: 20),
                  if (_nearby) ...[
                    _choices('장소 종류', ['산책·공원', '볼거리·문화', '맛집', '카페'],
                        _selected.contains, (v) => _toggle(_selected, v),
                        multiple: true),
                    _label('검색 기준'),
                    _segment(
                      const [
                        ('현재 위치', Icons.my_location_rounded),
                        ('지역 직접 입력', null),
                      ],
                      _useLocation || _locating ? 0 : 1,
                      (i) {
                        if (_locating) return;
                        if (i == 0) {
                          _locate();
                        } else {
                          setState(() => _useLocation = false);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    _locationStatus(),
                    const SizedBox(height: 12),
                    if (!_useLocation) ...[
                      TravelRegionField(
                        controller: _region,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => FocusScope.of(context).unfocus(),
                      ),
                      const SizedBox(height: 20),
                    ],
                    _radiusSlider(),
                  ],
                  if (_stay) ...[
                    _label('공간 구분'),
                    _segment(
                      const [('머물 숙소', null), ('잠깐 들를 공간', null)],
                      _space == '머물 숙소' ? 0 : 1,
                      (i) => setState(() {
                        final next = i == 0 ? '머물 숙소' : '잠깐 들를 공간';
                        if (next != _space) _extras.clear();
                        _space = next;
                      }),
                    ),
                    const SizedBox(height: 20),
                    _choices(
                        '선호 유형',
                        _space == '머물 숙소'
                            ? ['호텔', '펜션', '독채', '한옥']
                            : ['카페', '전시', '서점', '복합문화공간'],
                        _extras.contains,
                        (v) => _toggle(_extras, v),
                        multiple: true),
                    _choices(
                        '원하는 분위기',
                        ['조용한', '자연 속', '감성적인', '전망 좋은', '사진 찍기 좋은'],
                        _selected.contains,
                        (v) => _toggle(_selected, v),
                        multiple: true),
                    TravelRegionField(
                      controller: _region,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (!_nearby && !_stay) ...[
                    _choices('동행 유형', ['친구', '연인', '가족', '모임'],
                        (v) => _companion == v, (v) => _companion = v),
                    TravelRegionField(
                      controller: _region,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    ),
                    const SizedBox(height: 20),
                    _choices('여행 기간', ['반나절', '당일', '1박 2일', '2박 3일'],
                        (v) => _duration == v, (v) => _duration = v),
                    _choices(
                        '동행 배려 조건',
                        ['아이와 함께', '어르신과 함께', '여러 명이 함께', '걷기 적게'],
                        _extras.contains,
                        (v) => _toggle(_extras, v),
                        multiple: true),
                  ],
                  ]),
            ),
          ),
          // 추천받기 버튼은 내용과 따로 시트 맨 아래에 고정해요.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _valid ? _submit : null,
                      style: FilledButton.styleFrom(
                          backgroundColor: TN.primary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFFE8E8E9),
                          disabledForegroundColor: TN.outline,
                          minimumSize: const Size.fromHeight(52),
                          textStyle: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(TN.radiusMd))),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome, size: 18),
                            const SizedBox(width: 6),
                            Flexible(
                                child: Text(_button,
                                    textAlign: TextAlign.center)),
                          ]),
                    ),
                  ),
            ),
          ),
        ]),
      );
}

/// 시안의 흰 원 + 딥 틸 테두리 슬라이더 손잡이입니다.
class _RingThumb extends SliderComponentShape {
  const _RingThumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(24);
  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final canvas = context.canvas;
    canvas.drawCircle(center, 12, Paint()..color = Colors.white);
    canvas.drawCircle(
        center,
        11,
        Paint()
          ..color = TN.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }
}

/// 슬라이더 트랙을 좌우 여백 없이 내용 폭 전체로 그립니다.
class _FullWidthTrack extends RoundedRectSliderTrackShape {
  const _FullWidthTrack();
  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final height = sliderTheme.trackHeight ?? 4;
    final top = offset.dy + (parentBox.size.height - height) / 2;
    return Rect.fromLTWH(offset.dx, top, parentBox.size.width, height);
  }
}
