import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum DeviceSession { active, tookOver, replaced }

/// 한 계정을 가장 최근에 로그인한 기기 하나에서만 쓰게 합니다.
class DeviceSessionService {
  DeviceSessionService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  static const replacedNotice = '다른 기기에서 로그인해 이 기기에서는 로그아웃됐어요.';
  static const expiredNotice = '다른 기기에서 로그인했거나 로그인이 만료됐어요. 다시 로그인해 주세요.';

  /// 로그인 화면이 한 번 보여 줄, 로그아웃된 이유입니다.
  static final notice = ValueNotifier<String?>(null);

  /// 먼저 로그인한 기기를 로그아웃하고, 이 기기를 계속 써도 되는지 확인합니다.
  Future<DeviceSession> claim() async =>
      switch (await _client.rpc('claim_device_session')) {
        'replaced' => DeviceSession.replaced,
        'took_over' => DeviceSession.tookOver,
        _ => DeviceSession.active,
      };

  /// 이 기기에서만 로그아웃하고 이유를 남깁니다.
  Future<void> leave() async {
    notice.value = replacedNotice;
    await _client.auth.signOut(scope: SignOutScope.local);
  }
}
