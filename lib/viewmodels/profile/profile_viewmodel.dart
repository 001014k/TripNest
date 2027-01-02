import 'package:flutter/material.dart';
import '../../services/auth/device_session_service.dart';
import '../../services/auth/provider_disconnect_service.dart';
import '../../services/notifications/notification_service.dart';
import '../../services/auth/auth_service.dart';
import '../../models/profile/user_model.dart';
import '../../services/profile/user_service.dart';

class ProfileViewModel extends ChangeNotifier {
  bool _accountDisposed = false;
  @override
  void notifyListeners() {
    if (!_accountDisposed) super.notifyListeners();
  }

  final UserService _userService;

  ProfileViewModel({UserService? userService, AuthService? authService})
      : _userService = userService ?? UserService(),
        _injectedAuth = authService;
  final AuthService? _injectedAuth;
  // 로그아웃·탈퇴를 할 때만 만들어, 통계만 쓰는 테스트에서는 Supabase가 필요 없어요.
  late final AuthService _auth = _injectedAuth ?? AuthService();

  /// 오프라인이어도 로그아웃은 반드시 진행합니다.
  /// 푸시 기기 해제는 최선을 다하고, 실패하면 로그아웃 이벤트에서
  /// [NotificationService.clearSignedOutDevice]가 다시 정리합니다.
  Future<bool> signOut({
    Future<void> Function()? detachDevice,
    Future<void> Function()? signOutUser,
    bool Function()? hasSession,
  }) async {
    try {
      await (detachDevice ?? NotificationService().detachCurrentDevice)()
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('푸시 기기 해제 보류: $e');
    }
    try {
      await (signOutUser ?? _auth.signOut)();
      return true;
    } catch (e) {
      // 세션은 기기에서 먼저 지워지고 서버 통보만 실패한 경우는 성공입니다.
      debugPrint('로그아웃 서버 통보 실패: $e');
      final sessionLeft = hasSession?.call() ?? _auth.currentSession != null;
      return !sessionLeft;
    }
  }

  /// 내 정보 시트에 보여 줄 로그인 이메일입니다.
  String? get email => _auth.currentUser?.email;

  /// 소셜 로그인으로 받은 프로필 사진 주소입니다. 올바른 절대 주소가 아니면 null입니다.
  String? get avatarUrl {
    final raw = _auth.currentUser?.userMetadata?['avatar_url'];
    return raw is String && Uri.tryParse(raw)?.hasAbsolutePath == true
        ? raw
        : null;
  }

  Map<String, int>? _stats;
  Map<String, int>? get stats => _stats;

  /// 처음 불러올 때만 true입니다. 이미 표시 중인 데이터는 조용히 갱신합니다.
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// 프로필·통계 조회 오류입니다. 메뉴를 가리지 않고 프로필 영역에만 표시합니다.
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  /// 계정 탈퇴는 프로필 화면 상태와 분리합니다.
  bool _isDeleting = false;
  bool get isDeleting => _isDeleting;
  String? _deleteError;
  String? get deleteError => _deleteError;

  String? _nickname; // 닉네임 필드 추가
  String? get nickname => _nickname;

  List<UserModel> _searchResults = [];
  List<UserModel> get searchResults => _searchResults;

  final Set<String> _followingIds = {};
  Set<String> get followingIds => _followingIds;

  int _statsRequest = 0;
  Future<void> fetchUserStats(String userId) async {
    final request = ++_statsRequest;
    if (userId.isEmpty) {
      _errorMessage = "유효하지 않은 사용자 ID";
      notifyListeners();
      return;
    }

    // 이미 데이터가 있으면 화면을 스켈레톤으로 바꾸지 않습니다.
    if (_stats == null) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final (stats, profile) = await (
        _userService.getUserStats(userId),
        _userService.getProfileById(userId),
      ).wait;
      if (_accountDisposed || request != _statsRequest) return;
      _stats = stats;
      // 프로필 행이 없으면 기본 이름('여행자')으로 표시합니다.
      _nickname = profile?.nickname;
      _errorMessage = null;
    } catch (e, st) {
      if (_accountDisposed || request != _statsRequest) return;
      debugPrint('fetchUserStats 오류: $e');
      debugPrint(st.toString());
      _errorMessage = '프로필을 불러오지 못했어요. 다시 시도해 주세요.';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> deleteAccount() async {
    if (_isDeleting) return false;
    _isDeleting = true;
    _deleteError = null;
    notifyListeners();

    try {
      final user = _auth.currentUser;
      if (user == null) {
        _deleteError = "로그인 상태가 아닙니다.";
        _isDeleting = false;
        notifyListeners();
        return false;
      }

      final providerToken = _auth.currentSession?.providerToken;
      final providers =
          (user.identities ?? []).map((identity) => identity.provider).toList();

      // Edge Function 호출
      final response = await _auth.requestAccountDeletion();

      debugPrint("Edge Function Status: ${response.status}");
      debugPrint("Response Data Type: ${response.data.runtimeType}");

      final data = response.data;

      // ==================== 개선된 체크 로직 ====================
      bool isSuccess = false;

      if (response.status == 200) {
        if (data is Map) {
          isSuccess = data['success'] == true || data['success'] == 'true';
        } else if (data is String) {
          // JSON이 String으로 올 경우 대비
          isSuccess = data.contains('"success":true');
        }
      }
      // ====================================================

      if (isSuccess) {
        // 앱 계정 삭제가 확정된 뒤 공급자 토큰만 사용합니다.
        var notice = '계정을 삭제했어요. 그동안 이용해 주셔서 고마워요.';
        final disconnect = ProviderDisconnectService();
        try {
          final complete = await disconnect.disconnect(
              providers: providers, providerToken: providerToken);
          if (!complete) {
            notice =
                '앱 계정을 삭제했어요. Google·카카오 같은 외부 로그인 연결은 해당 계정의 연결된 앱 설정에서 확인해 주세요.';
          }
        } finally {
          disconnect.dispose();
        }
        // 로그아웃하면 앱이 첫 화면부터 다시 시작하므로 안내를 먼저 남겨 둡니다.
        DeviceSessionService.notice.value = notice;
        try {
          // 로그인 화면에 기억해 둔 이메일도 지웁니다.
          await _auth.saveUserCredentials('', '', false);
          await _auth.signOutLocally();
        } catch (error) {
          // 서버에서 확정된 삭제를 실패로 되돌리지 않습니다.
          debugPrint('탈퇴 뒤 기기 정리 실패: ${error.runtimeType}');
        }
        debugPrint("회원탈퇴 성공!");
        _isDeleting = false;
        notifyListeners();
        return true;
      } else {
        final errorMsg =
            (data is Map) ? (data['error'] ?? '알 수 없는 오류') : '탈퇴 처리 실패';
        throw Exception(errorMsg);
      }
    } catch (e) {
      debugPrint("탈퇴 실패 상세: $e");
      _deleteError = "탈퇴하지 못했어요. 네트워크를 확인하고 다시 시도해 주세요.";
      _isDeleting = false;
      notifyListeners();
      return false;
    }
  }

  // 닉네임 검색
  Future<void> searchUsers(String nickname, String currentUserId) async {
    if (nickname.isEmpty) {
      _searchResults = [];
      notifyListeners();
      return;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await _userService.searchUsersByNickname(nickname);
      // 자기 자신은 제외
      _searchResults = results.where((u) => u.id != currentUserId).toList();
    } catch (e) {
      _errorMessage = "사용자 검색 중 오류 발생";
    }

    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _accountDisposed = true;
    super.dispose();
  }
}
