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
            case "getShareKeyOwner":
                result(ShareKeychain.read()?["owner"])
            case "saveShareKey":
                let saved = (call.arguments as? [String: String]).map(ShareKeychain.save) ?? false
                result(saved ? nil : FlutterError(
                    code: "share_key", message: "공유 열쇠를 저장하지 못했습니다.", details: nil))
            case "clearShareKey":
                let key = ShareKeychain.read()?["key"]
                ShareKeychain.clear()
                result(key)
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

/// 공유 창이 서버에 링크를 등록할 때만 쓰는 열쇠를 앱 그룹 키체인에 보관합니다.
/// 로그인 정보가 아니며, 공유 창(ShareViewController)이 같은 항목을 읽습니다.
enum ShareKeychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "tripnest.link-share-key",
        kSecAttrAccount as String: "current",
        kSecAttrAccessGroup as String: "group.com.kimmyungjong.fluttertrip",
    ]

    static func read() -> [String: String]? {
        var item: CFTypeRef?
        let search = query.merging([kSecReturnData as String: true]) { _, new in new }
        guard SecItemCopyMatching(search as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: data)
    }

    static func save(_ value: [String: String]) -> Bool {
        guard let data = try? JSONEncoder().encode(value) else { return false }
        clear()
        let item = query.merging([
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]) { _, new in new }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func clear() {
        SecItemDelete(query as CFDictionary)
    }
}
