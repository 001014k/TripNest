import 'package:supabase_flutter/supabase_flutter.dart';

/// 사용자별 알림 설정(user_notification_settings)을 읽고 쓰는 데이터 계층입니다.
class NotificationSettingsService {
  NotificationSettingsService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  String? get currentUserId => _db.auth.currentUser?.id;
  String? get currentUserEmail => _db.auth.currentUser?.email;

  Future<Map<String, dynamic>?> fetch(String userId) => _db
      .from('user_notification_settings')
      .select()
      .eq('user_id', userId)
      .maybeSingle();

  /// 컬럼 하나만 바꿔 저장합니다. 행이 없으면 새로 만듭니다.
  Future<void> save(String userId, String column, bool value) =>
      _db.from('user_notification_settings').upsert({
        'user_id': userId,
        'updated_at': DateTime.now().toIso8601String(),
        column: value,
      }, onConflict: 'user_id');
}
