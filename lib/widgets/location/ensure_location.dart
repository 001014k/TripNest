import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../design/tripnest_tokens.dart';
import '../../models/auth/legal_document.dart';
import '../../services/auth/auth_service.dart';
import '../../services/auth/consent_service.dart';
import '../../services/location/location_access.dart';
import '../auth/legal_document_sheet.dart';
import '../common/app_overlays.dart';
import '../common/app_snack.dart';

/// 사용자가 위치가 필요한 기능을 직접 눌렀을 때만 부릅니다.
/// 약관 동의와 휴대폰 권한을 차례로 확인하고, 빠진 것만 묻습니다.
///
/// [guide]를 끄면 거절했을 때의 안내를 부른 화면에 맡깁니다.
Future<LocationStatus> ensureLocation(BuildContext context,
    {bool guide = true, Future<void> Function()? saveTerms}) async {
  if (!await LocationAccess.termsAgreed()) {
    if (!context.mounted) return LocationStatus.needsTerms;
    final agreed = await showAppSheet<bool>(
        context: context, builder: (_) => const LocationTermsSheet());
    if (agreed != true) return LocationStatus.needsTerms;
    try {
      await (saveTerms ?? _saveTerms)();
    } catch (error) {
      debugPrint('위치 약관 저장 실패: ${error.runtimeType}');
      if (context.mounted) {
        showAppSnack(context, '동의 내용을 저장하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요.');
      }
      return LocationStatus.needsTerms;
    }
  }
  var status = LocationStatus.serviceOff;
  var asked = false;
  try {
    if (await Geolocator.isLocationServiceEnabled()) {
      status = LocationAccess.of(await Geolocator.checkPermission());
      if (status == LocationStatus.denied) {
        asked = true;
        status = LocationAccess.of(await Geolocator.requestPermission());
      }
    }
  } catch (error) {
    // 권한 창이 이미 떠 있을 때 등입니다. 부른 화면이 멈추지 않게 합니다.
    debugPrint('위치 권한 확인 실패: ${error.runtimeType}');
    asked = true;
    status = LocationStatus.denied;
  }
  if (guide && status != LocationStatus.ready && context.mounted) {
    if (asked) {
      // 방금 거절했으므로 설정을 열라고 재촉하지 않습니다.
      showAppSnack(context, '위치를 허용하지 않아 이 기능을 쓸 수 없어요.');
    } else {
      await _openSettings(context, status);
    }
  }
  return status;
}

Future<void> _saveTerms() async {
  final user = AuthService().currentUser?.id;
  if (user == null) throw StateError('로그인이 필요합니다.');
  await ConsentService().saveLocation(user);
}

Future<void> _openSettings(BuildContext context, LocationStatus status) async {
  final serviceOff = status == LocationStatus.serviceOff;
  final open = await showDialog<bool>(
      context: context,
      builder: (_) => AppConfirmDialog(
          title: serviceOff ? '휴대폰의 위치가 꺼져 있어요' : '위치 사용이 꺼져 있어요',
          message: serviceOff
              ? '휴대폰 설정에서 위치를 켠 뒤 다시 눌러 주세요.'
              : '휴대폰 설정에서 TripNest의 위치를 허용한 뒤 다시 눌러 주세요.',
          confirmLabel: '설정 열기',
          icon: Icons.location_off_outlined));
  if (open != true) return;
  var opened = false;
  try {
    opened = serviceOff
        ? await Geolocator.openLocationSettings()
        : await Geolocator.openAppSettings();
  } catch (error) {
    debugPrint('설정 열기 실패: ${error.runtimeType}');
  }
  if (!opened && context.mounted) {
    showAppSnack(context, '설정을 열 수 없어요. 휴대폰의 설정 앱에서 켜 주세요.');
  }
}

/// 가입할 때 선택하지 않은 위치기반서비스 약관을 처음 필요한 순간에 보여 줍니다.
class LocationTermsSheet extends StatelessWidget {
  const LocationTermsSheet({super.key});

  @override
  Widget build(BuildContext context) => AppSheet(
        title: '위치기반서비스 약관',
        subtitle: '현재 위치를 쓰는 기능에는 약관 동의가 필요해요.',
        footer: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('약관에 동의하기'))),
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(
                  foregroundColor: TN.onSurfaceVariant,
                  minimumSize: const Size(48, 44)),
              child: const Text('동의하지 않기')),
        ]),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text(
                '내 위치 표시, 거리 계산, 주변 장소와 이야기, 날씨, AI 추천에 현재 위치를 써요.\n\n'
                '현재 위치는 서버에 저장하지 않고, 동의하지 않아도 다른 기능은 그대로 쓸 수 있어요.',
                style: TN.bodyMd),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: () => showLegalDocument(context,
                    LegalDocument.location.title, LegalDocument.location.file!),
                child: const Text('약관 전체 보기')),
          ),
        ],
      );
}
