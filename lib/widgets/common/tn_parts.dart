import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../navigation/tripnest_navigation.dart';

/// Clean Minimal 하위 화면에서 함께 쓰는 작은 부품들입니다.
/// (뒤로 가기 줄, 제목 묶음, 칩, 아이콘 칸, 썸네일, 안내 다이얼로그 등)

/// 하위 화면 맨 위 줄: 왼쪽 8에 뒤로 가기, 오른쪽에 동작 버튼.
class TNSubAppBar extends StatelessWidget {
  const TNSubAppBar({super.key, this.actions = const [], this.onBack});
  final List<Widget> actions;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            IconButton(
                tooltip: '뒤로 가기',
                onPressed: onBack ?? () => tripNestBack(context),
                color: TN.onSurface,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
            const Spacer(),
            ...actions,
          ]),
        ),
      );
}

/// 큰 제목 + 한 줄 설명.
class TNPageTitle extends StatelessWidget {
  const TNPageTitle(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(TN.pageMargin, 4, TN.pageMargin, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                      header: true, child: Text(title, style: TN.headlineLg)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!, style: TN.bodyMd),
                  ],
                ]),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// 입력칸 위 이름표(13/600).
class TNFieldLabel extends StatelessWidget {
  const TNFieldLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontSize: 13,
          height: 18 / 13,
          fontWeight: FontWeight.w600,
          color: TN.onSurface));
}

/// 목록 위 회색 소제목(13/600, onSurfaceVariant).
class TNSectionLabel extends StatelessWidget {
  const TNSectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Semantics(
                header: true,
                child: Text(text,
                    style: const TextStyle(
                        fontSize: 13,
                        height: 18 / 13,
                        fontWeight: FontWeight.w600,
                        color: TN.onSurfaceVariant)))),
        if (trailing != null) trailing!,
      ]);
}

InputDecoration tnInputDecoration(
    {required String hint, IconData? icon, Widget? suffix}) {
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(TN.radiusMd),
      borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
    prefixIcon: icon == null
        ? null
        : Icon(icon, size: 20, color: TN.onSurfaceVariant),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    enabledBorder: border(TN.outlineVariant, 1),
    focusedBorder: border(TN.primary, 1.5),
    errorBorder: border(TN.error, 1),
    focusedErrorBorder: border(TN.error, 1.5),
  );
}

/// 높이 36 알약 칩. 선택되면 primary로 채워요.
class TNChip extends StatelessWidget {
  const TNChip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap,
      this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Semantics(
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[
                    Icon(icon,
                        size: 16,
                        color: selected ? Colors.white : TN.onSurfaceVariant),
                    const SizedBox(width: 4),
                  ],
                  Text(label,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color:
                              selected ? Colors.white : TN.onSurfaceVariant)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// 가로로 흐르는 칩 줄(왼쪽 20 여백).
class TNChipRow extends StatelessWidget {
  const TNChipRow({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
        child: Row(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            children[i],
          ]
        ]),
      );
}

/// 작은 회색 태그(높이 24).
class TNTag extends StatelessWidget {
  const TNTag(this.label, {super.key, this.icon, this.primary = false});
  final String label;
  final IconData? icon;
  final bool primary;
  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
            color: primary ? TN.secondaryContainer : TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon,
                size: 14,
                color: primary ? TN.primaryContainer : TN.onSurfaceVariant),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: primary ? TN.primaryContainer : TN.onSurfaceVariant)),
        ]),
      );
}

enum TNTone { primary, warm, neutral, error, white }

const _sand = Color(0xFFEFE4D6);
const _warmFg = Color(0xFF634119);
const _hi = Color(0xFFE8E8E9);
const tnErrorContainer = Color(0xFFFFDAD6);
const tnOnErrorContainer = Color(0xFF93000A);

(Color, Color) _tone(TNTone tone) => switch (tone) {
      TNTone.primary => (TN.secondaryContainer, TN.primaryContainer),
      TNTone.warm => (_sand, _warmFg),
      TNTone.neutral => (_hi, TN.onSurfaceVariant),
      TNTone.error => (tnErrorContainer, tnOnErrorContainer),
      TNTone.white => (Colors.white, TN.primary),
    };

/// 색 조합의 (바탕, 글자) 색입니다.
(Color, Color) tnToneColors(TNTone tone) => _tone(tone);

/// 둥근 사각 아이콘 칸. 기본은 연회색 바탕에 primary 아이콘입니다.
class TNLead extends StatelessWidget {
  const TNLead(this.icon,
      {super.key,
      this.size = 40,
      this.radius = 12,
      this.iconSize,
      this.background = TN.surfaceContainerLow,
      this.foreground = TN.primary,
      this.circle = false});
  final IconData icon;
  final double size, radius;
  final double? iconSize;
  final Color background, foreground;
  final bool circle;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
              color: background,
              borderRadius: circle ? null : BorderRadius.circular(radius),
              shape: circle ? BoxShape.circle : BoxShape.rectangle),
          child: Icon(icon,
              size: iconSize ?? (size >= 52 ? 28 : size <= 32 ? 18 : 22),
              color: foreground),
        ),
      );
}

/// 사진 자리(사진이 없으면 톤 배경 + 아이콘).
class TNThumb extends StatelessWidget {
  const TNThumb(
      {super.key,
      required this.icon,
      this.imageUrl,
      this.size = 64,
      this.tone = TNTone.primary,
      this.radius = TN.radiusMd});
  final IconData icon;
  final String? imageUrl;
  final double size, radius;
  final TNTone tone;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _tone(tone);
    final placeholder = Container(
        color: bg,
        alignment: Alignment.center,
        child: Icon(icon, size: size >= 56 ? 26 : 22, color: fg));
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: size,
          height: size,
          child: imageUrl == null || imageUrl!.isEmpty
              ? placeholder
              : Image.network(imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => placeholder),
        ),
      ),
    );
  }
}

/// 이니셜 원형 아바타(사진이 있으면 사진). 이름마다 바탕 톤이 달라요.
class TNAvatar extends StatelessWidget {
  const TNAvatar(
      {super.key,
      required this.name,
      this.imageUrl,
      this.size = 40,
      this.online = false,
      this.ringColor = TN.canvas});
  final String name;
  final String? imageUrl;
  final double size;
  final bool online;

  /// 온라인 점 테두리 색(놓인 바탕색과 맞춰요).
  final Color ringColor;

  static const _tones = [
    (TN.secondaryContainer, TN.primaryContainer),
    (_sand, _warmFg),
    (_hi, TN.onSurfaceVariant),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first;
    final (bg, fg) = _tones[trimmed.hashCode.abs() % _tones.length];
    final url = imageUrl;
    final avatar = CircleAvatar(
      radius: size / 2,
      backgroundColor: bg,
      foregroundImage: url != null && url.startsWith('https://')
          ? NetworkImage(url)
          : null,
      child: Text(initial,
          style: TextStyle(
              fontSize: size * .38, fontWeight: FontWeight.w600, color: fg)),
    );
    final dot = (size * .2).clamp(10.0, 18.0);
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: avatar),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                    color: const Color(0xFF2E7D4F),
                    shape: BoxShape.circle,
                    border: Border.all(color: ringColor, width: dot * .2)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// 흰 카드(1px 헤어라인, 16 라운드). 자식 사이에 안쪽 구분선을 넣을 수 있어요.
class TNCard extends StatelessWidget {
  const TNCard(
      {super.key,
      required this.children,
      this.dividers = true,
      this.dividerIndent = 12,
      this.padding = EdgeInsets.zero});
  final List<Widget> children;
  final bool dividers;
  final double dividerIndent;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
        decoration: TN.card(),
        clipBehavior: Clip.antiAlias,
        padding: padding,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (dividers && i > 0)
                    Divider(
                        height: 1,
                        thickness: 1,
                        color: _hi,
                        indent: dividerIndent,
                        endIndent: dividerIndent),
                  children[i],
                ]
              ]),
        ),
      );
}

/// 회색 안쪽 상자(surfaceContainerLow, 12 라운드).
class TNInner extends StatelessWidget {
  const TNInner(
      {super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: child,
      );
}

/// 아이콘 + (제목) + 설명 한 줄짜리 안내.
class TNHintRow extends StatelessWidget {
  const TNHintRow(
      {super.key,
      required this.icon,
      required this.text,
      this.title,
      this.leadBackground = TN.surfaceContainerLow});
  final IconData icon;
  final String text;
  final String? title;
  final Color leadBackground;
  @override
  Widget build(BuildContext context) => Row(children: [
        TNLead(icon, size: 32, radius: 10, background: leadBackground),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title!,
                      style: const TextStyle(
                          fontSize: 14,
                          height: 18 / 14,
                          fontWeight: FontWeight.w600,
                          color: TN.onSurface)),
                Text(text, style: TN.bodySm),
              ]),
        ),
      ]);
}

/// 빈 상태 카드: 원형 아이콘, 제목, 설명, (버튼·안내).
class TNEmptyCard extends StatelessWidget {
  const TNEmptyCard(
      {super.key,
      required this.icon,
      required this.title,
      required this.message,
      this.children = const [],
      this.bordered = true});
  final IconData icon;
  final String title, message;
  final List<Widget> children;
  final bool bordered;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
        decoration: bordered ? TN.card() : null,
        child: Column(children: [
          TNLead(icon, size: 56, circle: true),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: TN.headlineSm),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: TN.bodyMd),
          if (children.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              children[i],
            ]
          ],
        ]),
      );
}

/// 확인 버튼 하나짜리 안내 다이얼로그.
class TNInfoDialog extends StatelessWidget {
  const TNInfoDialog(
      {super.key,
      required this.icon,
      required this.title,
      required this.message,
      this.buttonLabel = '확인',
      this.destructive = false});
  final IconData icon;
  final String title, message, buttonLabel;
  final bool destructive;
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: title,
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                        alignment: Alignment.centerLeft,
                        child: TNLead(icon,
                            size: 44,
                            circle: true,
                            background: destructive
                                ? tnErrorContainer
                                : TN.surfaceContainerLow,
                            foreground: destructive
                                ? tnOnErrorContainer
                                : TN.primary)),
                    const SizedBox(height: 12),
                    Text(title, style: TN.headlineSm),
                    const SizedBox(height: 8),
                    Text(message, style: TN.bodyMd),
                    const SizedBox(height: 20),
                    FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: TN.primary,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(TN.radiusMd))),
                        onPressed: () => Navigator.pop(context),
                        child: Text(buttonLabel)),
                  ]),
            ),
          ),
        ),
      );
}

/// 아이콘이 붙은 팝업 메뉴 항목. 삭제처럼 위험한 항목은 붉게 보여요.
PopupMenuItem<T> tnMenuItem<T>(T value, IconData icon, String label,
        {bool destructive = false}) =>
    PopupMenuItem<T>(
      value: value,
      height: 48,
      child: Row(children: [
        Icon(icon,
            size: 20, color: destructive ? TN.error : TN.onSurfaceVariant),
        const SizedBox(width: 12),
        Text(label,
            style: TextStyle(
                fontSize: 15,
                color: destructive ? TN.error : TN.onSurface)),
      ]),
    );

/// 팝업 메뉴 공통 모양(흰 바탕, 12 라운드, 헤어라인).
PopupMenuThemeData get tnMenuTheme => PopupMenuThemeData(
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 6,
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TN.radiusMd),
        side: const BorderSide(color: TN.outlineVariant)));

/// 주 버튼 / 보조 버튼 모양.
ButtonStyle tnPrimaryButton({double height = 48, bool destructive = false}) =>
    FilledButton.styleFrom(
        backgroundColor: destructive ? TN.error : TN.primary,
        disabledBackgroundColor:
            (destructive ? TN.error : TN.primary).withValues(alpha: .38),
        disabledForegroundColor: Colors.white,
        foregroundColor: Colors.white,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusMd)));

ButtonStyle tnSecondaryButton({double height = 48}) => OutlinedButton.styleFrom(
    foregroundColor: TN.onSurface,
    backgroundColor: Colors.white,
    minimumSize: Size(0, height),
    padding: const EdgeInsets.symmetric(horizontal: 20),
    side: const BorderSide(color: TN.outlineVariant),
    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TN.radiusMd)));

ButtonStyle tnPillButton({bool tonal = false}) => FilledButton.styleFrom(
    backgroundColor: tonal ? TN.surfaceContainerLow : TN.primary,
    foregroundColor: tonal ? TN.primary : Colors.white,
    disabledBackgroundColor: tonal ? TN.surfaceContainerLow : null,
    disabledForegroundColor: tonal ? TN.outline : null,
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    shape: const StadiumBorder());

/// 스위치 모양(켜짐 primary).
class TNSwitch extends StatelessWidget {
  const TNSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => Switch(
        value: value,
        onChanged: onChanged,
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? TN.primary : _hi),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      );
}

/// 한국어 날짜 "12월 20일".
String tnMonthDay(DateTime date) {
  final d = date.toLocal();
  return '${d.month}월 ${d.day}일';
}

/// "방금 / N분 전 / N시간 전 / 어제 / 12월 20일".
String tnRelative(DateTime date) {
  final diff = DateTime.now().difference(date.toLocal());
  if (diff.inMinutes < 1) return '방금';
  if (diff.inHours < 1) return '${diff.inMinutes}분 전';
  if (diff.inDays < 1) return '${diff.inHours}시간 전';
  if (diff.inDays == 1) return '어제';
  return tnMonthDay(date);
}
