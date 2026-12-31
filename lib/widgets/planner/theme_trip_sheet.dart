import 'travel_region_field.dart';
import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../services/ai/planner_prompts.dart';

/// 선택을 완료했을 때만 추천 요청을 반환합니다.
class ThemeTripSheet extends StatefulWidget {
  const ThemeTripSheet({super.key});

  @override
  State<ThemeTripSheet> createState() => _ThemeTripSheetState();
}

class _ThemeTripSheetState extends State<ThemeTripSheet> {
  final _regionController = TextEditingController();
  final _selected = <String>{};

  static const _themes = [
    (
      name: '힐링',
      description: '자연 속 산책과 여유로운 휴식',
      icon: Icons.spa_outlined,
    ),
    (
      name: '맛집',
      description: '지역 음식과 현지 맛집 탐방',
      icon: Icons.restaurant_outlined,
    ),
    (
      name: '카페',
      description: '분위기 좋은 카페와 디저트',
      icon: Icons.local_cafe_outlined,
    ),
  ];

  bool get _canSubmit =>
      _selected.isNotEmpty && _regionController.text.trim().isNotEmpty;

  @override
  void dispose() {
    _regionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_canSubmit) return;
    final themes = _themes.where((theme) => _selected.contains(theme.name));
    final request = PlannerPrompts.theme(
        _regionController.text, themes.map((theme) => theme.name));
    Navigator.of(context).pop(request);
  }

  void _toggle(String name) => setState(() {
        if (!_selected.add(name)) _selected.remove(name);
      });

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w600,
                color: TN.onSurface)),
      );

  Widget _themeCard(
      ({String name, String description, IconData icon}) theme) {
    final on = _selected.contains(theme.name);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: on,
        button: true,
        child: Material(
          color: on ? const Color(0xFFF5F9FB) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusLg),
            side: BorderSide(
                color: on ? TN.primary : TN.outlineVariant,
                width: on ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _toggle(theme.name),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(children: [
                AnimatedContainer(
                  duration: TN.stateChange,
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: on
                          ? TN.secondaryContainer
                          : TN.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(TN.radiusMd)),
                  child: Icon(theme.icon, size: 20, color: TN.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(theme.name, style: TN.titleMd),
                        const SizedBox(height: 2),
                        Text(theme.description, style: TN.bodySm),
                      ]),
                ),
                const SizedBox(width: 8),
                // 여러 개 고를 수 있어서 둥근 사각 체크박스를 써요.
                AnimatedContainer(
                  duration: TN.stateChange,
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: on ? TN.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                        color: on ? TN.primary : TN.outline, width: 1.5),
                  ),
                  child: on
                      ? const Icon(Icons.check_rounded,
                          size: 16, color: Colors.white)
                      : null,
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // 시안의 손잡이(36×4)입니다.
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
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('어떤 여행을 하고 싶으세요?', style: TN.headlineMd),
                            SizedBox(height: 4),
                            Text('원하는 테마를 함께 골라 주세요. 여러 개 선택할 수 있어요.',
                                style: TN.bodyMd),
                          ]),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: '닫기',
                      style: IconButton.styleFrom(
                          backgroundColor: TN.surfaceContainerLow,
                          foregroundColor: TN.onSurface),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  TravelRegionField(
                    controller: _regionController,
                    showPopular: true,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
                  _label('테마'),
                  for (final theme in _themes) _themeCard(theme),
                  const SizedBox(height: 12),
                  const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.schedule_rounded,
                          size: 14, color: TN.onSurfaceVariant),
                    ),
                    SizedBox(width: 4),
                    Expanded(
                      child: Text('기본 반나절 코스로 추천해요. 세부 조건은 채팅에서 조정할 수 있어요.',
                          style: TN.bodySm),
                    ),
                  ]),
                ],
              ),
            ),
          ),
          // 버튼은 시트 맨 아래에 고정해요.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _canSubmit ? _submit : null,
                  style: FilledButton.styleFrom(
                      backgroundColor: TN.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFE8E8E9),
                      disabledForegroundColor: TN.outline,
                      minimumSize: const Size.fromHeight(52),
                      textStyle: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TN.radiusMd))),
                  child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome, size: 18),
                        SizedBox(width: 6),
                        Flexible(
                            child: Text('선택한 테마로 추천받기',
                                textAlign: TextAlign.center)),
                      ]),
                ),
              ),
            ),
          ),
        ]),
      );
}
