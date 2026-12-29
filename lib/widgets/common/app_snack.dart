import 'package:flutter/material.dart';

/// 스낵바 · 토스트 패턴(Clean Minimal)
///
/// - 진한 inverse-surface(#2F3132) 바탕, 탭 바(또는 화면 하단) 위 20px에 떠요.
/// - 아이콘 색으로 성공 · 오류 · 안내를 구분해요.
/// - 되돌릴 수 있는 일에만 오른쪽 액션을 붙여요.
/// - 4초 뒤 사라지고, 다시 시도 액션이 있는 오류는 누를 때까지 남아요.
enum AppSnackKind { success, error, info }

abstract final class AppSnackColors {
  static const background = Color(0xFF2F3132);
  static const text = Color(0xFFF0F1F2);
  static const action = Color(0xFFA0CDE1);
  static const success = Color(0xFFA0CDE1);
  static const error = Color(0xFFFFB4AB);
}

final _errorPattern = RegExp(r'못했어요|못해|못하|실패|오류|연결을 확인');
final _successPattern = RegExp(r'(했|었|았|였|냈|갔|왔|됐)어요[.!]?$');
final _lockPattern = RegExp(r'(소유자|내가 쓴 글)만');

/// 메시지 문구로 종류를 짐작해요. 명시한 [AppSnackKind]가 있으면 그것을 따라요.
AppSnackKind inferSnackKind(String message) {
  final text = message.trim();
  if (_errorPattern.hasMatch(text)) return AppSnackKind.error;
  if (_successPattern.hasMatch(text)) return AppSnackKind.success;
  return AppSnackKind.info;
}

/// 디자인 패턴에 맞춘 [SnackBar]를 만들어요.
///
/// ```dart
/// ScaffoldMessenger.of(context).showSnackBar(appSnackBar('장소를 저장했어요'));
/// ScaffoldMessenger.of(context).showSnackBar(appSnackBar(
///     '저장한 장소를 불러오지 못했어요. 연결을 확인해 주세요.',
///     actionLabel: '다시 시도', onAction: reload));
/// ```
SnackBar appSnackBar(
  String message, {
  AppSnackKind? kind,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  final resolved = kind ?? inferSnackKind(message);
  final hasAction = actionLabel != null && onAction != null;
  final persistent = resolved == AppSnackKind.error && hasAction;
  final IconData leading = icon ??
      switch (resolved) {
        AppSnackKind.success => Icons.check_circle_rounded,
        AppSnackKind.error =>
          message.contains('연결') ? Icons.wifi_off_rounded : Icons.error_rounded,
        AppSnackKind.info => _lockPattern.hasMatch(message)
            ? Icons.lock_rounded
            : Icons.info_rounded,
      };
  final iconColor = switch (resolved) {
    AppSnackKind.success => AppSnackColors.success,
    AppSnackKind.error => AppSnackColors.error,
    AppSnackKind.info => AppSnackColors.text,
  };
  return SnackBar(
    content: Row(children: [
      Icon(leading, size: 18, color: iconColor),
      const SizedBox(width: 10),
      Expanded(
        child: Text(message,
            style: const TextStyle(
                fontSize: 14, height: 20 / 14, color: AppSnackColors.text)),
      ),
    ]),
    action: hasAction
        ? SnackBarAction(
            label: actionLabel,
            textColor: AppSnackColors.action,
            onPressed: onAction,
          )
        : null,
    // 다시 시도가 필요한 오류는 사용자가 누르거나 닫을 때까지 남겨요.
    duration: duration ??
        (persistent ? const Duration(days: 1) : const Duration(seconds: 4)),
    showCloseIcon: persistent,
    closeIconColor: AppSnackColors.text,
  );
}

/// 지금 떠 있는 스낵바를 바로 바꿔 보여 줘요.
void showAppSnack(
  BuildContext context,
  String message, {
  AppSnackKind? kind,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(appSnackBar(message,
        kind: kind,
        icon: icon,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration));
}
