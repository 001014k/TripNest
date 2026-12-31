import Flutter
import UIKit
import GoogleMaps
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // ✅ Google Maps API Key 설정
        if let apiKey = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String {
            GMSServices.provideAPIKey(apiKey)
        }

        // iOS 10+ 알림 권한 요청
        if #available(iOS 10.0, *) {
            UNUserNotificationCenter.current().delegate = self
            let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
            UNUserNotificationCenter.current().requestAuthorization(
                options: authOptions,
                completionHandler: { _, _ in })
        }

        application.registerForRemoteNotifications()

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    // ✅ 플러그인 등록 + MethodChannel 설정은 여기서 해야 함
    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        // 플러그인 등록 (Firebase 포함)
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

        // ✅ App Group Platform Channel 설정
        let channel = FlutterMethodChannel(
            name: "com.fluttertrip.appgroup",
            binaryMessenger: engineBridge.applicationRegistrar.messenger()
        )

        channel.setMethodCallHandler { [weak self] call, result in
            print("▶️ MethodChannel 호출: \(call.method)")

            switch call.method {
            case "getSharedAddress":
                print("🔍 getSharedAddress 처리 시작")
                self?.handleGetSharedAddress(result: result)
            case "clearSharedAddress":
                print("🔍 clearSharedAddress 처리 시작")
                self?.handleClearSharedAddress(result: result)
            default:
                print("⚠️ 미구현 메서드 호출: \(call.method)")
                result(FlutterMethodNotImplemented)
            }
        }
    }

    // 포그라운드에서 알림 표시
    @available(iOS 10.0, *)
    override func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.alert, .badge, .sound])
    }

    // ✅ 공유 주소 읽기
    private func handleGetSharedAddress(result: FlutterResult) {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.com.kimmyungjong.fluttertrip"
        ) else {
            print("❌ App Group 경로 가져오기 실패")
            result(nil)
            return
        }

        print("📂 App Group 경로: \(containerURL.path)")

        let fileURL = containerURL.appendingPathComponent("shared_address.txt")
        do {
            let content = try String(contentsOf: fileURL, encoding: .utf8)
            result(content)
        } catch {
            print("⚠️ 공유 주소 파일 없음 또는 읽기 실패: \(error)")
            result(nil)
        }
    }

    // ✅ 공유 주소 삭제
    private func handleClearSharedAddress(result: FlutterResult) {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.com.kimmyungjong.fluttertrip"
        ) else {
            print("❌ App Group 경로 가져오기 실패")
            result(false)
            return
        }

        let fileURL = containerURL.appendingPathComponent("shared_address.txt")
        do {
            try FileManager.default.removeItem(at: fileURL)
            print("🗑️ 공유 주소 삭제 완료")
            result(true)
        } catch {
            print("⚠️ 공유 주소 삭제 실패: \(error)")
            result(false)
        }
    }
}