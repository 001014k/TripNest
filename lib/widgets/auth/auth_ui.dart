import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';

/// 시작·인증 화면(로그인, 회원가입, 비밀번호 찾기, 약관, 닉네임)에서 함께 쓰는
/// Clean Minimal 공통 UI입니다. 캔버스 배경 · 1px 헤어라인 입력창 ·
/// 높이 52 기본 버튼 · 하단 고정 CTA 패턴을 한곳에서 맞춥니다.

/// 가운데 제목과 뒤로 가기 버튼이 있는 56px 앱바입니다.
class AuthAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AuthAppBar({super.key, required this.title, this.onBack});

  final String title;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) => AppBar(
        backgroundColor: TN.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        toolbarHeight: 56,
        foregroundColor: TN.onSurface,
        automaticallyImplyLeading: false,
        // 되돌아갈 화면이 없으면(가입 흐름 중 교체된 화면 등) 뒤로 가기를 숨깁니다.
        leading: onBack != null || Navigator.canPop(context)
            ? IconButton(
                tooltip: '뒤로 가기',
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: onBack ?? () => Navigator.maybePop(context),
              )
            : null,
        title: Text(title, style: TN.headlineSm),
      );
}

/// 앱바 아래 스크롤 영역과 하단 고정 버튼으로 이루어진 인증 화면 뼈대입니다.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    this.title,
    this.onBack,
    required this.children,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(
        TN.pageMargin, 20, TN.pageMargin, TN.sectionGap),
  });

  final String? title;
  final VoidCallback? onBack;
  final List<Widget> children;
  final Widget? bottom;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TN.canvas,
        appBar:
            title == null ? null : AuthAppBar(title: title!, onBack: onBack),
        body: SafeArea(
          top: title == null,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: padding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                  if (bottom != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          TN.pageMargin, 8, TN.pageMargin, 16),
                      child: bottom,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// 26px 헤드라인과 14px 보조 설명입니다.
class AuthHeading extends StatelessWidget {
  const AuthHeading(
      {super.key, required this.title, this.subtitle, this.leading});

  final String title;
  final String? subtitle;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[leading!, const SizedBox(height: 12)],
          Semantics(header: true, child: Text(title, style: TN.headlineLg)),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle!, style: TN.bodyMd),
          ],
        ],
      );
}

/// 입력창 위 13px 라벨입니다.
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(label,
            style: const TextStyle(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w600,
                color: TN.onSurface)),
      );
}

/// 52px 높이 · 12 라운드 · 1px 헤어라인 입력창 스타일입니다.
InputDecoration authInputDecoration({
  String? hint,
  IconData? prefixIcon,
  Widget? suffixIcon,
  String? errorText,
  String? helperText,
  String? counterText,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
          borderRadius: BorderRadius.circular(TN.radiusMd),
          borderSide: BorderSide(color: color, width: width));
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 20, color: TN.onSurfaceVariant),
    suffixIcon: suffixIcon,
    suffixIconColor: TN.onSurfaceVariant,
    errorText: errorText,
    errorMaxLines: 2,
    errorStyle: TN.bodySm.copyWith(color: TN.error),
    helperText: helperText,
    helperMaxLines: 2,
    helperStyle: TN.bodySm,
    counterText: counterText,
    counterStyle: TN.bodySm,
    filled: true,
    fillColor: TN.surface,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: border(TN.outlineVariant),
    enabledBorder: border(TN.outlineVariant),
    disabledBorder: border(TN.outlineVariant.withValues(alpha: .6)),
    focusedBorder: border(TN.primary, 1.5),
    errorBorder: border(TN.error, 1.5),
    focusedErrorBorder: border(TN.error, 1.5),
  );
}

/// 높이 52 · 딥 틸 기본 버튼입니다. [loading] 중에는 스피너를 보여 줍니다.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton(
      {super.key,
      required this.label,
      required this.onPressed,
      this.loading = false});

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        width: double.infinity,
        child: FilledButton(
          onPressed: loading ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: TN.primary,
            foregroundColor: TN.onPrimary,
            disabledBackgroundColor: TN.primary.withValues(alpha: .38),
            disabledForegroundColor: TN.onPrimary,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TN.radiusMd)),
            textStyle:
                const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: TN.onPrimary))
              : Text(label),
        ),
      );
}

/// 흰 배경 · 헤어라인 보조 버튼입니다(소셜 로그인 등).
class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leading,
    this.background = TN.surface,
    this.foreground = TN.onSurface,
    this.bordered = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? leading;
  final Color background;
  final Color foreground;
  final bool bordered;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: background,
            foregroundColor: foreground,
            side: bordered ? TN.hairline : BorderSide.none,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TN.radiusMd)),
            textStyle:
                const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 8)],
              Flexible(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      );
}

/// 22px · 7 라운드 체크 표시입니다. 탭 처리는 감싸는 위젯이 맡습니다.
class AuthCheckMark extends StatelessWidget {
  const AuthCheckMark({super.key, required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: TN.stateChange,
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: checked ? TN.primary : TN.surface,
          borderRadius: BorderRadius.circular(7),
          border:
              Border.all(color: checked ? TN.primary : TN.outline, width: 1.5),
        ),
        child: checked
            ? const Icon(Icons.check_rounded, size: 16, color: TN.onPrimary)
            : null,
      );
}

/// 회색 안내 상자(도움말 · 가이드라인)입니다.
class AuthGuideBox extends StatelessWidget {
  const AuthGuideBox(
      {super.key, required this.title, required this.items, this.icon});

  final String title;
  final List<String> items;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(TN.cardPadding),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: TN.primary),
                const SizedBox(width: 8),
              ],
              Expanded(child: Text(title, style: TN.labelLg)),
            ]),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                        padding: EdgeInsets.fromLTRB(4, 0, 8, 0),
                        child: Text('•', style: TN.bodySm)),
                    Expanded(child: Text(item, style: TN.bodySm)),
                  ],
                ),
              ),
          ],
        ),
      );
}

/// 입력 아래 상태 메시지(성공은 틸, 오류는 레드)입니다.
class AuthStatusText extends StatelessWidget {
  const AuthStatusText(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? TN.error : TN.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            size: 16, color: color),
        const SizedBox(width: 4),
        Expanded(child: Text(text, style: TN.bodySm.copyWith(color: color))),
      ]),
    );
  }
}
