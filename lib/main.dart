import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'services/auth/secure_session_storage.dart';
import 'widgets/auth/account_scope.dart';
import 'views/onboarding/app_guide_view.dart';
import 'views/onboarding/onboarding_gate.dart';
import 'views/notifications/notifications_view.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'navigation/app_tab_shell.dart';
import 'navigation/app_page_route.dart';
import 'views/community/community_board_view.dart';
import 'views/schedule/schedule_view.dart';
import 'viewmodels/home/home_weather_viewmodel.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertrip/design/app_design.dart';
import 'package:fluttertrip/views/profile/profile_view.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fluttertrip/views/shared_links/shared_address_handler.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';
import 'package:fluttertrip/env.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'services/places/legacy_photo_cache_cleanup.dart';
import 'models/shared_links/shared_link_model.dart';

// 뷰모델 가져오기
import 'firebase_options.dart';
import 'viewmodels/map/mapsample_viewmodel.dart';
import 'viewmodels/friends/friend_management_viewmodel.dart';
import 'viewmodels/lists/list_viewmodel.dart';
import 'viewmodels/profile/profile_viewmodel.dart';
import 'viewmodels/auth/splash_viewmodel.dart';
import 'viewmodels/shared_links/shared_link_viewmodel.dart';
import 'viewmodels/home/home_viewmodel.dart';
import 'viewmodels/markers/marker_list_screen_viewmodel.dart';

// 서비스 가져오기
import 'services/auth/auth_service.dart';
import 'services/auth/device_session_service.dart';
import 'services/infrastructure/user_changes_service.dart';
import 'services/markers/marker_service.dart';
import 'services/notifications/notification_service.dart';
import 'services/shared_links/link_share_key_service.dart';

// 화면 가져오기
import 'views/auth/forgot_password_view.dart';
import 'views/auth/terms_agreement_view.dart';
import 'views/friends/friend_management_view.dart';
import 'views/map/mapsample_view.dart';
import 'views/auth/signup_view.dart';
import 'views/auth/splash_screen_view.dart';
import 'views/auth/login_option_view.dart';
import 'views/home/home_view.dart';
import 'views/lists/list_view.dart';
import 'views/shared_links/shared_link_view.dart';
import 'views/shared_links/shared_link_detail_view.dart';
import 'views/markers/marker_list_screen_view.dart';
import 'views/auth/nickname_dialog_view.dart';
import 'views/notifications/notification_settings_view.dart';

/// ✅ 전역 Navigator Key
GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

Future<void> main() async {
  // 오류 메시지에는 사용자 ID나 닉네임이 든 조회 주소가 섞일 수 있어,
  // 배포한 앱에서는 debugPrint 로그를 기기에 남기지 않습니다.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};

  WidgetsFlutterBinding.ensureInitialized();

  // ==================== Firebase 초기화 ====================
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    debugPrint('✅ Firebase 초기화 성공');
  } catch (e, stack) {
    debugPrint('❌ Firebase 초기화 실패: $e');
    debugPrint('$stack');
    // 여기서 return 하지 말고 Supabase는 계속 초기화
  }
  final options = Firebase.app().options;
  debugPrint("현재 앱의 프로젝트 ID: ${options.projectId}");
  debugPrint("현재 앱의 Sender ID: ${options.messagingSenderId}");

  // intl 및 Hive 초기화
  await initializeDateFormatting('ko_KR');
  await Hive.initFlutter();
  try {
    await LegacyPhotoCacheCleanup.run();
  } catch (_) {
    // 완료 표시를 남기지 않아 다음 실행에 재시도합니다. 이전 캐시는 읽지 않습니다.
    debugPrint('기존 사진 캐시 삭제를 다음 실행에 다시 시도합니다.');
  }

  // ==================== Supabase 초기화 ====================
  try {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: kIsWeb
            ? null
            : SecureSessionStorage(
                sessionKey:
                    'sb-${Uri.parse(Env.supabaseUrl).host.split('.').first}-auth-token',
              ),
      ),
    );
    debugPrint('✅ Supabase 초기화 성공');
  } catch (e) {
    debugPrint('❌ Supabase 초기화 실패: $e');
  }

  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('password');
  String? savedLanguage = prefs.getString('language');

  if (savedLanguage == null) {
    final deviceLang = PlatformDispatcher.instance.locale.languageCode;
    savedLanguage =
        (deviceLang == 'ko' || deviceLang == 'en') ? deviceLang : 'en';
    await prefs.setString('language', savedLanguage);
  }

  runApp(
    AccountScope(
        builder: (context) => MultiProvider(
              providers: [
                ChangeNotifierProvider(create: (_) => AppTabController()),
                ChangeNotifierProvider(create: (_) => HomeWeatherViewModel()),
                ChangeNotifierProvider(create: (_) => MapSampleViewModel()),
                ChangeNotifierProvider(create: (_) => SharedLinkViewModel()),
                ChangeNotifierProvider(
                  create: (_) =>
                      FriendManagementViewModel()..subscribeToPresence(),
                ),
                ChangeNotifierProvider(
                    create: (_) => ListViewModel()..loadLists()),
                ChangeNotifierProvider(create: (_) => ProfileViewModel()),
                ChangeNotifierProvider(create: (_) => SplashViewModel()),
                // 공동 편집자·장소 저장·리스트에 장소 담기 ViewModel은 각 화면이 만들고 정리합니다.
                ChangeNotifierProvider(create: (_) => HomeDashboardViewModel()),
                ChangeNotifierProvider(
                  create: (_) => MarkerListViewModel(Supabase.instance.client),
                ),
              ],
              child: MyApp(),
            )),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  StreamSubscription<Uri?>? _sub;
  StreamSubscription<AuthState>? _authSub;
  StreamSubscription? _uriSub;
  StreamSubscription<RemoteMessage>? _pushSub;
  RealtimeChannel? _deviceChannel;
  String? _deviceOwner;
  Future<void> _deviceCheck = Future.value();

  @override
  void initState() {
    super.initState();
    navigatorKey = GlobalKey<NavigatorState>();
    WidgetsBinding.instance.addObserver(this);

    unawaited(_initializeBackgroundServices());
    _listenToOpenedPush();
    _authSub = AuthService().authStateChanges.listen((data) {
      if (data.event == AuthChangeEvent.signedOut) {
        _watchDevice(null);
        if (data.signOutReason != null &&
            data.signOutReason != SignOutReason.userInitiated) {
          DeviceSessionService.notice.value ??=
              DeviceSessionService.expiredNotice;
        }
        unawaited(
            _bestEffort(() => NotificationService().clearSignedOutDevice()));
        unawaited(_bestEffort(() => LinkShareKeyService().sync()));
        return;
      }
      final user = data.session?.user;
      if (user != null) {
        debugPrint('🔐 로그인 감지 - FCM 초기화 시작');

        // FCM 초기화 + 토큰 리프레시
        unawaited(_initializeBackgroundServices());
      }
    });
  }

  /// 로그인·실행·복귀가 겹쳐도 차례로 확인합니다. 이 기기를 더 쓸 수 없으면 로그아웃합니다.
  Future<bool> _checkDevice() {
    final result = _deviceCheck.then((_) async {
      final user = AuthService().currentUser;
      if (user == null) return false;
      _watchDevice(user.id);
      final service = DeviceSessionService();
      switch (await service.claim().timeout(const Duration(seconds: 10))) {
        case DeviceSession.replaced:
          await service.leave();
          return false;
        case DeviceSession.tookOver:
          // 서버가 이전 열쇠를 모두 지웠으므로 새로 받게 합니다.
          await _bestEffort(() => LinkShareKeyService().clear());
        case DeviceSession.active:
      }
      return true;
    }).catchError((Object error) {
      // 인터넷이 없을 때 로그아웃시키지 않습니다. 다음 실행이나 복귀에서 다시 확인합니다.
      debugPrint('기기 확인 보류: ${error.runtimeType}');
      return true;
    });
    _deviceCheck = result;
    return result;
  }

  /// 켜 둔 채로 다른 기기에서 로그인하면 바로 알아차리게 합니다.
  void _watchDevice(String? userId) {
    if (!mounted || userId == _deviceOwner) return;
    _deviceOwner = userId;
    unawaited(_deviceChannel?.unsubscribe());
    _deviceChannel = userId == null
        ? null
        : UserChangesService().watch('device-session-$userId', userId,
            {'device_session_changes': () => unawaited(_checkDevice())});
  }

  Future<void> _initializeBackgroundServices() async {
    if (!await _checkDevice()) return;
    await Future.wait([
      _bestEffort(() => NotificationService().initializePushNotifications()),
      _bestEffort(() => MarkerService().syncOfflineMarkers()),
      _bestEffort(() => LinkShareKeyService().sync()),
    ]);
  }

  /// 앱이 꺼져 있거나 뒤에 있을 때 도착한 알림을 눌러 들어온 경우입니다.
  void _listenToOpenedPush() {
    if (kIsWeb || Firebase.apps.isEmpty) return;
    void open(RemoteMessage? message) {
      final type = message?.data['type'];
      if (type is! String || !type.startsWith('shared_link')) return;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          final context = navigatorKey.currentContext;
          if (context != null) openSharedLinksFromPush(context);
        })
        ..ensureVisualUpdate();
    }

    _pushSub = FirebaseMessaging.onMessageOpenedApp.listen(open);
    unawaited(_bestEffort(() async =>
        open(await FirebaseMessaging.instance.getInitialMessage())));
  }

  Future<void> _bestEffort(Future<void> Function() task) async {
    try {
      await task().timeout(const Duration(seconds: 20));
    } catch (_) {
      debugPrint('백그라운드 초기화 보류: 다음 로그인 또는 실행에서 재시도');
    }
  }

  // ✅ 앱 생명주기 변경 감지: 포그라운드 전환 시 공유 처리
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkDevice().then((active) async {
        if (active) {
          await _bestEffort(() => NotificationService().connectIfNeeded());
        }
      }));
      final context = navigatorKey.currentContext;
      if (context != null) {
        handleIncomingSharedAddress(context);
      }
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _authSub?.cancel();
    _uriSub?.cancel();
    _pushSub?.cancel();
    unawaited(_deviceChannel?.unsubscribe());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) => ShadTheme(
        data: AppDesign.shadTheme,
        child: MaterialApp(
          locale: const Locale('ko', 'KR'),
          supportedLocales: const [Locale('ko', 'KR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppDesign.lightTheme,
          // 홈만 진한 상단바라 흰 글자를 씁니다. 다른 화면으로 옮겼을 때
          // 흰 글자가 남지 않도록 앱 전체의 기본값을 어두운 글자로 둡니다.
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark,
              child: child ?? const SizedBox.shrink()),
          initialRoute: '/splash',
          onGenerateRoute: (settings) {
            final builders = <String, WidgetBuilder>{
              '/splash': (context) => SplashScreenView(),
              '/login_option': (context) => CombinedLoginView(),
              '/signup': (context) => SignupPage(),
              '/forgot_password': (context) => ForgotPasswordView(),
              '/map': (context) => MapSampleView(),
              '/community': (context) => const CommunityBoardView(),
              '/schedule': (context) => const ScheduleView(),
              '/friend_management': (context) => FriendManagementView(),
              '/home': (context) => HomeDashboardView(),
              '/list': (context) => ListPage(),
              '/app_guide': (context) => const AppGuideView(),
              '/shared_link': (context) => SharedLinkView(
                  showGuide: (settings.arguments is Map) &&
                      (settings.arguments as Map)['showGuide'] == true),
              '/shared_link_detail': (context) {
                final link = ModalRoute.of(context)!.settings.arguments
                    as SharedLinkModel;
                return SharedLinkDetailView(link: link);
              },
              '/marker_list': (context) => MarkerListScreen(),
              '/notifications': (context) => const NotificationsView(),
              '/notification_settings': (context) =>
                  const NotificationSettingsView(),
              '/profile': (context) {
                final args =
                    ModalRoute.of(context)!.settings.arguments as String? ??
                        AuthService().currentUser?.id ??
                        '';
                return ProfilePage(userId: args);
              },
              '/terms_agreement': (context) =>
                  TermsAgreementPage(userId: settings.arguments as String),
              '/nickname_setup': (context) {
                final userId =
                    ModalRoute.of(context)!.settings.arguments as String;
                return NicknameSetupPage(userId: userId);
              },
            };
            if (AppTabController.routes.contains(settings.name)) {
              return AppPageRoute<dynamic>(
                  settings: settings,
                  motion: AppMotion.fade,
                  builder: (context) => OnboardingGate(
                      shouldDefer: () => context
                          .read<SharedLinkViewModel>()
                          .hasPendingSharedUrl,
                      child: AppTabShell(
                        controller: context.read<AppTabController>(),
                        initialRoute: settings.name!,
                        builders: {
                          for (final route in AppTabController.routes)
                            route: builders[route]!
                        },
                      )));
            }
            final builder = builders[settings.name];
            if (builder == null) return null;
            return AppPageRoute<dynamic>(
                settings: settings,
                builder: builder,
                motion: settings.name == '/login_option' ||
                        settings.name == '/splash'
                    ? AppMotion.fade
                    : settings.name == '/signup' ||
                            settings.name == '/terms_agreement' ||
                            settings.name == '/nickname_setup'
                        ? AppMotion.editor
                        : AppMotion.detail);
          },
        ),
      ),
    );
  }
}
