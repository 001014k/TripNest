import '../common/app_overlays.dart';
import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

/// 작은 화면이나 큰 글자 설정에서도 위치 복구 안내를 스크롤할 수 있게 합니다.
class NearbyLocationNotice extends StatelessWidget {
  const NearbyLocationNotice(
      {super.key,
      required this.onRetry,
      this.needsSettings = true,
      this.needsTerms = false});

  /// 위치기반서비스 약관에 동의하지 않았으면 true입니다.
  final bool needsTerms;

  /// 위치 기능이나 권한이 꺼져 있으면 true, 허용했지만 위치를 못 찾았으면 false입니다.
  final bool needsSettings;
  final VoidCallback onRetry;

  Future<void> _showHelp(BuildContext context) async {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    await showAppSheet<void>(
      context: context,
      builder: (sheetContext) {
        Future<void> openSettings({required bool app}) async {
          var opened = false;
          try {
            opened = app
                ? await Geolocator.openAppSettings()
                : await Geolocator.openLocationSettings();
          } catch (_) {
            // 일부 기기는 요청한 설정 화면을 바로 열지 못해요.
          }
          if (!sheetContext.mounted || opened) return;
          ScaffoldMessenger.of(sheetContext).showSnackBar(
              appSnackBar('설정을 열 수 없어요. 아래 안내에 따라 기기의 설정 앱에서 확인해 주세요.'));
        }

        return AppSheet(
          title: '내 주변 이야기를 보려면',
          singleLineTitle: true,
          subtitle: '기기 위치와 앱 권한, 두 가지를 확인해 주세요.',
          footer: FilledButton.icon(
            onPressed: () => openSettings(app: true),
            icon: const Icon(Icons.settings_outlined, size: 20),
            label: const Text('TripNest 설정 열기', textAlign: TextAlign.center),
            style: FilledButton.styleFrom(
              backgroundColor: TN.primary,
              foregroundColor: TN.onPrimary,
              minimumSize: const Size.fromHeight(52),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(TN.radiusMd)),
            ),
          ),
          children: [
            _LocationHelpStep(
                number: '1',
                icon: Icons.location_on_outlined,
                title: '기기의 위치 기능 켜기',
                description:
                    ios ? '설정 → 개인정보 보호 및 보안 → 위치 서비스' : '설정 → 위치 → 위치 사용',
                setting: ios ? '위치 서비스 켜기' : '위치 사용 켜기',
                action: TextButton.icon(
                  onPressed: () => openSettings(app: false),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('기기 위치 설정 열기'),
                )),
            _LocationHelpStep(
                number: '2',
                icon: Icons.person_pin_circle_outlined,
                title: 'TripNest의 위치 접근 허용',
                description: '아래 버튼으로 앱 설정을 열고 위치 권한을 선택해 주세요.',
                setting: ios ? '앱을 사용하는 동안' : '앱 사용 중에만 허용'),
            _LocationHelpStep(
                number: '3',
                icon: Icons.refresh_rounded,
                title: '앱으로 돌아와 다시 확인',
                description: '설정을 마쳤다면 주변 이야기를 다시 불러와보세요.',
                action: TextButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    onRetry();
                  },
                  child: const Text('설정했어요 · 다시 시도'),
                )),
            const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Text('기기에 따라 설정 화면과 메뉴 이름이 다를 수 있어요.',
                    style: TextStyle(
                        fontSize: 12, height: 1.4, color: Color(0xff777777)))),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(TN.pageMargin, 28, TN.pageMargin, 96),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
          decoration: TN.card(),
          child: Column(children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                  color: TN.secondaryContainer, shape: BoxShape.circle),
              child: Icon(
                  needsSettings
                      ? Icons.location_off_outlined
                      : Icons.location_searching_rounded,
                  size: 28,
                  color: TN.primaryContainer),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: const Text('현재 위치를 확인할 수 없어요',
                  textAlign: TextAlign.center, style: TN.headlineSm),
            ),
            const SizedBox(height: 6),
            Text(
                needsTerms
                    ? '내 주변의 여행 이야기를 보려면\n위치기반서비스 약관 동의가 필요해요.'
                    : needsSettings
                        ? '내 주변의 여행 이야기를 보여드리기 위해\n위치 서비스가 필요해요.'
                        : '위치 신호가 약하면 시간이 걸릴 수 있어요.\n잠시 후 다시 시도해 주세요.',
                textAlign: TextAlign.center,
                style: TN.bodyMd),
            if (needsSettings) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                    color: TN.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(TN.radiusMd)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          ios
                              ? '설정 > 개인정보 보호 > 위치 서비스에서'
                              : '설정 > 위치에서 위치 사용을 켜고',
                          style: TN.bodySm),
                      const SizedBox(height: 4),
                      const Text('TripNest의 위치 접근을 허용해 주세요.', style: TN.bodySm),
                    ]),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                    backgroundColor: TN.primary,
                    foregroundColor: TN.onPrimary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TN.radiusMd)),
                    textStyle: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                child: Text(needsTerms ? '약관 확인하기' : '다시 시도하기'),
              ),
            ),
            if (!needsTerms) const SizedBox(height: 8),
            if (!needsTerms)
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () => _showHelp(context),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: TN.onSurface,
                      backgroundColor: TN.surface,
                      side: TN.hairline,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TN.radiusMd)),
                      textStyle: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  child: const Text('위치 설정 방법 보기'),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Text(
            needsSettings || needsTerms
                ? '위치를 허용하지 않아도 최근·인기 이야기는 볼 수 있어요.'
                : '최근·인기 이야기는 지금도 볼 수 있어요.',
            textAlign: TextAlign.center,
            style: TN.bodySm),
      ]),
    );
  }
}

class _LocationHelpStep extends StatelessWidget {
  const _LocationHelpStep(
      {required this.number,
      required this.icon,
      required this.title,
      required this.description,
      this.setting,
      this.action});
  final String number, title, description;
  final IconData icon;
  final String? setting;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    color: TN.primary, shape: BoxShape.circle),
                child: Text(number,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700))),
            const SizedBox(width: 10),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.4))),
          ]),
          const SizedBox(height: 12),
          Text(description,
              style: const TextStyle(
                  fontSize: 14, height: 1.5, color: Color(0xff626269))),
          if (setting != null) ...[
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 20),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(setting!,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)))
            ]),
          ],
          if (action != null) ...[const SizedBox(height: 4), action!],
        ]),
      );
}
