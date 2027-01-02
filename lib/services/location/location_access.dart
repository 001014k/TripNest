import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../auth/auth_service.dart';
import '../auth/consent_service.dart';

enum LocationStatus { ready, needsTerms, serviceOff, denied, deniedForever }

/// 현재 위치를 써도 되는지 확인합니다. 여기서는 사용자에게 아무것도 묻지 않습니다.
///
/// 권한을 묻는 일은 사용자가 직접 누른 기능에서 `ensureLocation`만 합니다.
abstract final class LocationAccess {
  /// 위치기반서비스 약관에 동의했는지입니다. 테스트에서 바꿔 씁니다.
  @visibleForTesting
  static Future<bool> Function() termsCheck = _savedTerms;

  static Future<bool> _savedTerms() async {
    final user = AuthService().currentUser?.id;
    return user != null && await ConsentService().isLocationAgreed(user);
  }

  /// 확인하지 못하면 동의한 것으로 보지 않습니다.
  static Future<bool> termsAgreed() async {
    try {
      return await termsCheck();
    } catch (error) {
      debugPrint('위치 약관 확인 실패: ${error.runtimeType}');
      return false;
    }
  }

  static LocationStatus of(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse =>
          LocationStatus.ready,
        LocationPermission.deniedForever => LocationStatus.deniedForever,
        _ => LocationStatus.denied,
      };

  /// 화면이 열릴 때처럼 자동으로 위치를 쓰려는 곳에서 확인합니다.
  static Future<bool> ready() async {
    try {
      return await Geolocator.isLocationServiceEnabled() &&
          of(await Geolocator.checkPermission()) == LocationStatus.ready &&
          await termsAgreed();
    } catch (error) {
      debugPrint('위치 상태 확인 실패: ${error.runtimeType}');
      return false;
    }
  }
}
