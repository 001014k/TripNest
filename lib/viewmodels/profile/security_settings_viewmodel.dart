import '../../services/auth/auth_service.dart';

/// 로그인 및 보안 화면에 보여 줄 계정 정보입니다.
/// 화면이 만들어질 때 한 번만 만들고, 다시 그릴 때는 재사용합니다.
class SecuritySettingsViewModel {
  SecuritySettingsViewModel({AuthService? authService}) {
    final user = (authService ?? AuthService()).currentUser;
    email = user?.email;
    final connected = <String>{};
    for (final identity in user?.identities ?? const []) {
      final provider = identity.provider.toLowerCase();
      if (provider.isNotEmpty) connected.add(provider);
    }
    _addProvider(connected, user?.appMetadata['provider']);
    _addProvider(connected, user?.appMetadata['providers']);
    providers = connected;
  }

  late final String? email;
  late final Set<String> providers;
  int get connectedCount =>
      providers.intersection({'email', 'google', 'kakao'}).length;

  void _addProvider(Set<String> providers, Object? value) {
    if (value is String && value.isNotEmpty) {
      providers.add(value.toLowerCase());
    } else if (value is List) {
      for (final item in value) {
        _addProvider(providers, item);
      }
    }
  }
}
