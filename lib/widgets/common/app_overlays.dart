import 'package:flutter/material.dart';
import '../../design/app_design.dart';
import '../../design/app_springs.dart';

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

class AppConfirmDialog extends StatelessWidget {
  const AppConfirmDialog(
      {super.key,
      required this.title,
      required this.message,
      this.confirmLabel = '확인',
      this.destructive = false,
      this.icon = Icons.help_outline_rounded});
  final String title, message, confirmLabel;
  final bool destructive;
  final IconData icon;

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        backgroundColor: AppDesign.cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        icon: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: destructive
                      ? AppDesign.travelStamp.withValues(alpha: .08)
                      : AppDesign.secondaryBg,
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(icon,
                  size: 24,
                  color:
                      destructive ? AppDesign.travelStamp : AppDesign.primary),
            )),
        title: Text(title, style: AppDesign.headingMedium),
        content: Text(message,
            style:
                AppDesign.bodyMedium.copyWith(color: AppDesign.secondaryText)),
        actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        actions: [
          AppDialogActions(
            cancel: TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('취소')),
            confirm: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor:
                        destructive ? AppDesign.travelStamp : AppDesign.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(88, 48)),
                onPressed: () => Navigator.pop(context, true),
                child: Text(confirmLabel)),
          ),
        ],
      );
}

class AppLoadingDialog extends StatelessWidget {
  const AppLoadingDialog({super.key, required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Dialog(
            child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: 16),
            Flexible(child: Text(message, style: AppDesign.bodyMedium)),
          ]),
        )),
      );
}

class AppTextInputDialog extends StatefulWidget {
  const AppTextInputDialog(
      {super.key,
      required this.title,
      required this.hint,
      required this.submitLabel,
      this.subtitle,
      this.keyboardType,
      this.icon = Icons.edit_outlined});
  final String title, hint, submitLabel;
  final String? subtitle;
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

  void _submit() {
    if (_submitted || !_form.currentState!.validate()) return;
    _submitted = true;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.title, style: AppDesign.headingMedium),
        content: Form(
            key: _form,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.subtitle != null) ...[
                    Text(widget.subtitle!, style: AppDesign.bodySmall),
                    const SizedBox(height: 16)
                  ],
                  TextFormField(
                    controller: _controller,
                    autofocus: true,
                    keyboardType: widget.keyboardType,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                        hintText: widget.hint,
                        prefixIcon: Icon(widget.icon, size: 20)),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? widget.hint
                        : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                ])),
        actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        actions: [
          AppDialogActions(
            cancel: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('취소')),
            confirm: FilledButton(
                onPressed: _submit, child: Text(widget.submitLabel)),
          ),
        ],
      );
}

/// 좁은 대화상자에서도 문구를 과도하게 줄이지 않고 버튼을 사용할 수 있게 합니다.
class AppDialogActions extends StatelessWidget {
  const AppDialogActions(
      {super.key, required this.cancel, required this.confirm});
  final Widget cancel;
  final Widget confirm;

  @override
  Widget build(BuildContext context) {
    // AlertDialog(scrollable: true)는 IntrinsicWidth로 측정하므로
    // LayoutBuilder 대신 화면 폭(다이얼로그 여백 약 128pt 제외)으로 판단합니다.
    final stacked = MediaQuery.sizeOf(context).width - 128 < 260 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.2;
    return SizedBox(
      width: double.infinity,
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [confirm, const SizedBox(height: 8), cancel])
          : Row(children: [
              Expanded(child: cancel),
              const SizedBox(width: 12),
              Expanded(child: confirm)
            ]),
    );
  }
}
