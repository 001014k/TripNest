import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  NotificationService({SupabaseClient? supabase})
      : _supabase = supabase ?? Supabase.instance.client;

  final SupabaseClient _supabase;
  static StreamSubscription<String>? _tokenRefreshSubscription;

  static const _androidNotifications =
      MethodChannel('fluttertrip/notifications');
  static StreamSubscription<RemoteMessage>? _foregroundSubscription;
  static Future<bool>? _initializing;

  static Future<void>? _clearingDevice;
  static String? _initializingOwner;
  static int _generation = 0;
  static int? _initializingGeneration;
  static Future<void> _pendingTokenWrites = Future<void>.value();

  /// 이 기기의 알림 연결을 마친 계정입니다.
  static String? _connectedOwner;

  static bool _allowed(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  /// 권한 창을 열지 않고 상태만 읽습니다. 알림을 쓸 수 없는 환경이면 null입니다.
  static Future<AuthorizationStatus?> permissionStatus() async {
    if (kIsWeb || Firebase.apps.isEmpty) return null;
    return (await FirebaseMessaging.instance.getNotificationSettings())
        .authorizationStatus;
  }

  /// 휴대폰의 권한 창을 열고, 허용하면 바로 알림을 연결합니다.
  Future<bool> requestPermissionAndConnect() async {
    if (kIsWeb || Firebase.apps.isEmpty) return false;
    final settings = await FirebaseMessaging.instance
        .requestPermission(alert: true, badge: true, sound: true);
    if (!_allowed(settings.authorizationStatus)) return false;
    // 허용하기 전에 시작한 연결은 권한이 없다고 끝나므로 기다렸다가 새로 합니다.
    await _initializing;
    return initializePushNotifications();
  }

  /// 휴대폰 설정에서 알림을 켜고 돌아온 경우에만 새로 연결합니다.
  Future<void> connectIfNeeded() async {
    final owner = _supabase.auth.currentUser?.id;
    if (owner == null || owner == _connectedOwner) return;
    await initializePushNotifications();
  }

  Future<bool> initializePushNotifications() async {
    await _clearingDevice;
    final owner = _supabase.auth.currentUser?.id;
    if (owner == null) return false;
    while (_initializing != null) {
      if (_initializingOwner == owner &&
          _initializingGeneration == _generation) {
        return _initializing!;
      }
      await _initializing;
      if (_supabase.auth.currentUser?.id != owner) return false;
    }
    _initializingOwner = owner;
    final generation = ++_generation;
    _initializingGeneration = generation;
    final operation = _initializePush(owner, generation);
    _initializing = operation;
    try {
      return await operation;
    } finally {
      if (identical(_initializing, operation)) _initializing = null;
    }
  }

  bool _isCurrent(String owner, int generation) =>
      _generation == generation && _supabase.auth.currentUser?.id == owner;

  /// 서버 세션 만료나 강제 로그아웃에도 이전 기기의 수신 토큰을 폐기합니다.
  Future<void> clearSignedOutDevice() {
    return _clearingDevice ??= _clearSignedOutDevice().whenComplete(() {
      _clearingDevice = null;
    });
  }

  Future<void> _clearSignedOutDevice() async {
    ++_generation;
    _connectedOwner = null;
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    await _foregroundSubscription?.cancel();
    _foregroundSubscription = null;
    await _pendingTokenWrites;
    if (!kIsWeb && Firebase.apps.isNotEmpty) {
      await FirebaseMessaging.instance.deleteToken();
    }
  }

  /// 현재 기기만 해제하며 다른 기기의 로그인과 알림은 유지합니다.
  Future<void> detachCurrentDevice() async {
    ++_generation;
    _connectedOwner = null;
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    await _foregroundSubscription?.cancel();
    _foregroundSubscription = null;
    await _pendingTokenWrites;
    if (kIsWeb || Firebase.apps.isEmpty) return;
    final messaging = FirebaseMessaging.instance;
    final token = await messaging.getToken();
    if (token == null) return;
    try {
      await _supabase.rpc('remove_user_push_token', params: {'p_token': token});
    } catch (_) {
      // 서버 해제에 실패해도 이전 계정에 전달되지 않도록 기기 토큰을 폐기합니다.
      await messaging.deleteToken();
    }
  }

  Future<bool> _initializePush(String owner, int generation) async {
    if (!_isCurrent(owner, generation) || kIsWeb || Firebase.apps.isEmpty) {
      return false;
    }
    try {
      final messaging = FirebaseMessaging.instance;
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _foregroundSubscription?.cancel();
        _foregroundSubscription = null;
        await _androidNotifications.invokeMethod<void>('initialize');
        _foregroundSubscription ??=
            FirebaseMessaging.onMessage.listen((message) async {
          if (!_isCurrent(owner, generation) || message.notification == null) {
            return;
          }
          try {
            await _androidNotifications.invokeMethod<void>('show', {
              'id': message.messageId ?? DateTime.now().toIso8601String(),
              'title': message.notification?.title,
              'body': message.notification?.body,
            });
          } catch (error) {
            debugPrint('안드로이드 알림 표시 실패: $error');
          }
        });
      }
      // 로그인이나 앱 시작 때는 묻지 않습니다. 권한은 필요한 순간에 따로 요청합니다.
      final settings = await messaging.getNotificationSettings();
      if (!_allowed(settings.authorizationStatus)) return false;
      await messaging.setForegroundNotificationPresentationOptions(
          alert: true, badge: true, sound: true);
      if (!_isCurrent(owner, generation)) return false;
      await _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = messaging.onTokenRefresh.listen(
        (token) => unawaited(
            _savePushToken(token, owner, generation).catchError((Object error) {
          debugPrint('푸시 토큰 저장 실패: $error');
        })),
        onError: (Object error) => debugPrint('푸시 토큰 갱신 실패: $error'),
      );
      // 알림 권한이 허용된 뒤에도 APNs 등록 완료까지 시간이 걸릴 수 있습니다.
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        var ready = false;
        for (var attempt = 0; attempt < 10; attempt++) {
          if (await messaging.getAPNSToken() != null) {
            ready = true;
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        if (!ready) return false;
      }
      final token = await messaging.getToken();
      if (token == null) return false;
      await _savePushToken(token, owner, generation);
      if (!_isCurrent(owner, generation)) return false;
      _connectedOwner = owner;
      return true;
    } catch (error) {
      debugPrint('푸시 알림 연결 실패: $error');
      return false;
    }
  }

  Future<void> _savePushToken(String token, String owner, int generation) {
    final operation = _pendingTokenWrites.then((_) async {
      if (!_isCurrent(owner, generation)) return;
      await _supabase.rpc('save_user_push_token', params: {
        'p_token': token,
        'p_platform': defaultTargetPlatform.name,
      });
    });
    _pendingTokenWrites =
        operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  Future<void> refreshPushTokenOnLogin() async {
    await initializePushNotifications();
  }

  // notifyMarkerAddedToList는 그대로 유지
  Future<void> notifyMarkerAddedToList({
    required String listId,
    required String markerId,
    required String markerTitle,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    try {
      final result = await _supabase.rpc(
        'notify_list_marker_added',
        params: {
          'p_list_id': listId,
          'p_marker_id': markerId,
          'p_marker_title': markerTitle,
        },
      );

      final notificationIds = _extractNotificationIds(result);
      debugPrint('📋 생성된 알림: ${notificationIds.length}개');

      if (notificationIds.isEmpty) {
        debugPrint('⚠️ notification_ids가 비어있음');
        return;
      }

      debugPrint('🚀 send-push-notification 함수 호출 시작');
      await _supabase.functions.invoke(
        'send-push-notification',
        body: {'notification_ids': notificationIds},
      );
      debugPrint('✅ send-push-notification 호출 완료');
    } catch (e, stackTrace) {
      debugPrint('❌ 마커 추가 알림 생성 실패: $e');
      debugPrint('$stackTrace');
    }
  }

  Future<void> notifyFriendRequest(String requestId) =>
      _notify('notify_friend_request', {'p_request_id': requestId});

  Future<void> notifyListUpdated(String listId, String change) =>
      _notify('notify_list_updated', {'p_list_id': listId, 'p_change': change});

  /// 서버 함수가 이미 만든 알림을 기기로 보냅니다.
  Future<void> sendCreated(dynamic result) =>
      _send('report_content', () async => result);

  Future<void> _notify(String function, Map<String, dynamic> params) =>
      _send(function, () => _supabase.rpc(function, params: params));

  Future<void> _send(String function, Future<dynamic> Function() create) async {
    if (_supabase.auth.currentUser == null) return;
    try {
      final result = await create();
      final ids = _extractNotificationIds(result);
      if (ids.isEmpty) return;
      await _supabase.functions
          .invoke('send-push-notification', body: {'notification_ids': ids});
    } catch (error) {
      // 알림 전송 실패로 이미 완료된 사용자 작업을 취소하지 않습니다.
      debugPrint('알림 전송 실패 ($function): $error');
    }
  }

  List<String> _extractNotificationIds(dynamic result) {
    if (result is Map && result['notification_ids'] is List) {
      return (result['notification_ids'] as List)
          .map((id) => id.toString())
          .toList();
    }
    return const [];
  }
}
