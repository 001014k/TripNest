import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../design/app_design.dart';
import '../../design/app_springs.dart';
import '../../design/tripnest_tokens.dart';

/// 고정 헤더와 독립적으로 스크롤되는 본문을 갖춘 공통 소형 시트입니다.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  // 손잡이는 끌어 올려 더 보는(높이가 바뀌는) 시트에만 둡니다. 선택용 짧은 시트는 X로 닫아요.
  bool showDragHandle = false,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: showDragHandle,
      backgroundColor: AppDesign.cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      clipBehavior: Clip.antiAlias,
      // 버튼으로 여는 시트는 튀김 없는 스프링으로 올라오고 같은 길로 내려갑니다.
      sheetAnimationStyle: AppSpring.sheetStyle(context),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
            top: showDragHandle ? 0 : 20,
            bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: (MediaQuery.sizeOf(context).height -
                      MediaQuery.viewInsetsOf(context).bottom) *
                  .82),
          child: builder(context),
        ),
      ),
    );

class AppSheet extends StatelessWidget {
  const AppSheet(
      {super.key,
      required this.title,
      this.subtitle,
      this.singleLineTitle = false,
      this.expand = false,
      this.contentKey,
      this.slideDirection = 1,
      required this.children,
      this.footer});
  final String title;
  final String? subtitle;
  final bool singleLineTitle;
  final bool expand;
  final Key? contentKey;
  final double slideDirection;
  final List<Widget> children;
  final Widget? footer;

  Widget _body(BuildContext context) {
    final list = ListView(
      key: contentKey,
      shrinkWrap: !expand,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: children,
    );
    if (contentKey == null) return list;
    return ClipRect(
        child: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset(
                (child.key == contentKey ? 1 : -1) * slideDirection * .08, 0),
            end: Offset.zero,
          ).animate(animation),
          child: IgnorePointer(
              ignoring: child.key != contentKey,
              child: ExcludeSemantics(
                  excluding: child.key != contentKey, child: child)),
        ),
      ),
      child: list,
    ));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Column(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
                child: Row(
                    crossAxisAlignment: singleLineTitle
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            if (singleLineTitle)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(title,
                                    maxLines: 1,
                                    style: AppDesign.headingMedium),
                              )
                            else
                              Text(title, style: AppDesign.headingMedium),
                            if (subtitle != null && !singleLineTitle) ...[
                              const SizedBox(height: 8),
                              Text(subtitle!, style: AppDesign.bodySmall),
                            ],
                          ])),
                      IconButton(
                          tooltip: '닫기',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, size: 21)),
                    ]),
              ),
              if (singleLineTitle && subtitle != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(subtitle!, style: AppDesign.bodySmall),
                  ),
                ),
              const Divider(height: 1, color: AppDesign.separator),
              Flexible(
                  fit: expand ? FlexFit.tight : FlexFit.loose,
                  child: _body(context)),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: SizedBox(width: double.infinity, child: footer),
                ),
            ]),
      );
}

class AppSheetOption extends StatelessWidget {
  const AppSheetOption(
      {super.key,
      required this.title,
      required this.onTap,
      this.subtitle,
      this.icon,
      this.selected = false,
      this.destructive = false});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected, destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppDesign.travelStamp : AppDesign.primaryText;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: selected ? AppDesign.secondaryBg : AppDesign.cardBg,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          selected: selected,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: icon == null
              ? null
              : Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                      color: AppDesign.secondaryBg,
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 20, color: color),
                ),
          title:
              Text(title, style: AppDesign.bodyMedium.copyWith(color: color)),
          subtitle: subtitle == null
              ? null
              : Text(subtitle!, style: AppDesign.bodySmall),
          trailing: Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.chevron_right_rounded,
              size: 20,
              color: selected ? AppDesign.primary : AppDesign.subtleText),
          onTap: onTap,
        ),
      ),
    );
  }
}

// ── 다이얼로그 (Clean Minimal) ─────────────────────────────────────
// 흰 카드 · 모서리 28 · 가운데 정렬 원형 아이콘 · 테두리 취소 + 채운 실행 버튼.

const _dialogInset = EdgeInsets.symmetric(horizontal: 28, vertical: 24);
const _errorContainer = Color(0xFFFFDAD6);
const _onErrorContainer = Color(0xFF93000A);

ButtonStyle _dialogCancelStyle() => OutlinedButton.styleFrom(
    foregroundColor: TN.onSurface,
    backgroundColor: Colors.white,
    side: TN.hairline,
    minimumSize: const Size.fromHeight(48),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(TN.radiusMd)));

ButtonStyle _dialogConfirmStyle({bool destructive = false}) =>
    FilledButton.styleFrom(
        backgroundColor: destructive ? TN.error : TN.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusMd)));

/// 다이얼로그 맨 위의 원형 아이콘입니다. 삭제처럼 되돌릴 수 없는 동작은 붉은 톤을 써요.
class AppDialogIcon extends StatelessWidget {
  const AppDialogIcon(
      {super.key, required this.icon, this.destructive = false, this.size = 48});
  final IconData icon;
  final bool destructive;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
              color: destructive ? _errorContainer : TN.surfaceContainerLow,
              shape: BoxShape.circle),
          child: Icon(icon,
              size: 24, color: destructive ? _onErrorContainer : TN.primary),
        ),
      );
}

/// 다이얼로그 안에서 대상(장소 등)을 보여주는 회색 카드입니다.
class AppDialogDetail extends StatelessWidget {
  const AppDialogDetail(
      {super.key, required this.title, this.subtitle, this.leading});
  final String title;
  final String? subtitle;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Row(children: [
          if (leading != null) ...[
            ClipRRect(
                borderRadius: BorderRadius.circular(TN.radiusMd),
                child: SizedBox(width: 44, height: 44, child: leading)),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TN.labelLg),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodySm),
                ]),
          ),
        ]),
      );
}

class AppConfirmDialog extends StatelessWidget {
  const AppConfirmDialog(
      {super.key,
      required this.title,
      required this.message,
      this.confirmLabel = '확인',
      this.cancelLabel = '취소',
      this.destructive = false,
      this.showCancel = true,
      this.icon = Icons.help_outline_rounded,
      this.detail});
  final String title, message, confirmLabel, cancelLabel;
  final bool destructive;

  /// 고를 것이 없는 안내면 꺼서 확인 버튼 하나만 둡니다.
  final bool showCancel;
  final IconData icon;

  /// 아이콘·문구 아래에 보여줄 대상 카드입니다. 보통 [AppDialogDetail]을 넣어요.
  final Widget? detail;

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: _dialogInset,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Semantics(
              scopesRoute: true,
              explicitChildNodes: true,
              namesRoute: true,
              label: title,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                      child: AppDialogIcon(
                          icon: icon, destructive: destructive)),
                  const SizedBox(height: 16),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: TN.headlineSm.copyWith(color: TN.onSurface)),
                  if (message.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(message,
                        textAlign: TextAlign.center, style: TN.bodyMd),
                  ],
                  if (detail != null) ...[
                    const SizedBox(height: 16),
                    detail!,
                  ],
                  const SizedBox(height: 24),
                  AppDialogActions(
                    cancel: showCancel
                        ? OutlinedButton(
                            style: _dialogCancelStyle(),
                            onPressed: () => Navigator.pop(context, false),
                            child: Text(cancelLabel))
                        : null,
                    confirm: FilledButton(
                        style: _dialogConfirmStyle(destructive: destructive),
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(confirmLabel, textAlign: TextAlign.center)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class AppLoadingDialog extends StatelessWidget {
  const AppLoadingDialog(
      {super.key, required this.message, this.detail = '잠시만 기다려주세요.'});
  final String message;
  final String? detail;
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          insetPadding: _dialogInset,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
              child: Semantics(
                liveRegion: true,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: TN.primary,
                          backgroundColor: Color(0xFFE8E8E9))),
                  const SizedBox(height: 16),
                  Text(message,
                      textAlign: TextAlign.center, style: TN.titleMd),
                  if (detail != null) ...[
                    const SizedBox(height: 4),
                    Text(detail!,
                        textAlign: TextAlign.center, style: TN.bodySm),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
}

class AppTextInputDialog extends StatefulWidget {
  const AppTextInputDialog(
      {super.key,
      required this.title,
      required this.hint,
      required this.submitLabel,
      this.subtitle,
      this.label,
      this.keyboardType,
      this.showPaste = false,
      this.icon = Icons.edit_outlined});
  final String title, hint, submitLabel;

  /// 입력칸 오른쪽에 '붙여넣기' 버튼을 둡니다(링크 입력 등).
  final bool showPaste;
  final String? subtitle;

  /// 입력창 위에 보일 이름표입니다. 비우면 표시하지 않아요.
  final String? label;
  final TextInputType? keyboardType;
  final IconData icon;
  @override
  State<AppTextInputDialog> createState() => _AppTextInputDialogState();
}

class _AppTextInputDialogState extends State<AppTextInputDialog> {
  final _controller = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _submitted = false;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
  }

  void _submit() {
    if (_submitted || !_form.currentState!.validate()) return;
    _submitted = true;
    Navigator.pop(context, _controller.text.trim());
  }

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(TN.radiusMd),
      borderSide: BorderSide(color: color, width: width));

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: _dialogInset,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                      alignment: Alignment.centerLeft,
                      child: AppDialogIcon(icon: widget.icon, size: 44)),
                  const SizedBox(height: 12),
                  Text(widget.title,
                      style: TN.headlineSm.copyWith(color: TN.onSurface)),
                  if (widget.subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(widget.subtitle!, style: TN.bodyMd),
                  ],
                  const SizedBox(height: 16),
                  if (widget.label != null) ...[
                    Text(widget.label!,
                        style: const TextStyle(
                            fontSize: 13,
                            height: 18 / 13,
                            fontWeight: FontWeight.w600,
                            color: TN.onSurface)),
                    const SizedBox(height: 6),
                  ],
                  TextFormField(
                    controller: _controller,
                    autofocus: true,
                    keyboardType: widget.keyboardType,
                    textInputAction: TextInputAction.done,
                    style: const TextStyle(fontSize: 15, color: TN.onSurface),
                    decoration: InputDecoration(
                      hintText: widget.hint,
                      hintStyle: const TextStyle(color: Color(0xFF6B7276)),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 15),
                      enabledBorder: _border(TN.outlineVariant, 1),
                      focusedBorder: _border(TN.primary, 1.5),
                      errorBorder: _border(TN.error, 1),
                      focusedErrorBorder: _border(TN.error, 1.5),
                      suffixIcon: widget.showPaste
                          ? Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: TextButton(
                                  style: TextButton.styleFrom(
                                      foregroundColor: TN.primary,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8)),
                                  onPressed: _paste,
                                  child: const Text('붙여넣기')),
                            )
                          : null,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? widget.hint
                        : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
                  AppDialogActions(
                    cancel: OutlinedButton(
                        style: _dialogCancelStyle(),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('취소')),
                    confirm: FilledButton(
                        style: _dialogConfirmStyle(),
                        onPressed: _submit,
                        child: Text(widget.submitLabel)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// 좁은 화면이나 큰 글자에서는 버튼을 세로로 쌓아 문구가 잘리지 않게 합니다.
class AppDialogActions extends StatelessWidget {
  const AppDialogActions(
      {super.key, required this.cancel, required this.confirm});
  final Widget? cancel;
  final Widget confirm;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.sizeOf(context).width - 96 < 260 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.2;
    final cancel = this.cancel;
    return SizedBox(
      width: double.infinity,
      child: cancel == null
          ? confirm
          : stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [confirm, const SizedBox(height: 8), cancel])
          : Row(children: [
              Expanded(child: cancel),
              const SizedBox(width: 8),
              Expanded(child: confirm)
            ]),
    );
  }
}
