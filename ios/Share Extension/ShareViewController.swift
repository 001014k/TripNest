import UIKit
import Social
import UniformTypeIdentifiers

class ShareViewController: UIViewController {

    private var didFinish = false

    override func viewDidLoad() {
        super.viewDidLoad()

        NSLog("🚀 [SHARE EXTENSION] 시작")

        guard let extensionItem =
        extensionContext?.inputItems.first as? NSExtensionItem else {

            NSLog("❌ extensionItem 없음")
            showFailureAlert()
            return
        }

        // ============================================================
        // 1. attachments 확인
        // ============================================================

        let attachments = extensionItem.attachments ?? []
        let attributedContentText =
        extensionItem.attributedContentText?.string

        NSLog("📦 attachments 개수: \(attachments.count)")

        if attachments.isEmpty {

            NSLog("⚠️ attachments 없음")

            // attachment가 없어도 attributedContentText에
            // URL이 들어있을 가능성이 있으므로 확인
            if let text =
            extensionItem.attributedContentText?.string {

                processText(text)

            } else {

                NSLog("❌ URL / Text 모두 없음")
                showFailureAlert()
            }

            return
        }

        // ============================================================
        // 2. 모든 attachment의 타입을 먼저 확인
        // ============================================================

        for (index, provider) in attachments.enumerated() {

            NSLog("================================")
            NSLog("📦 attachment[\(index)]")
            NSLog("📋 types: \(provider.registeredTypeIdentifiers)")

            if provider.hasItemConformingToTypeIdentifier(
                   UTType.url.identifier
               ) {

                NSLog("🔗 attachment[\(index)] → URL 지원")
            }

            if provider.hasItemConformingToTypeIdentifier(
                   UTType.plainText.identifier
               ) {

                NSLog("📝 attachment[\(index)] → Plain Text 지원")
            }

            if provider.hasItemConformingToTypeIdentifier(
                   UTType.image.identifier
               ) {

                NSLog("🖼️ attachment[\(index)] → Image 지원")
            }
        }

        NSLog("================================")

        // ============================================================
        // 3. URL attachment를 최우선으로 찾는다.
        //
        // 중요:
        // attachment[0]이 plain-text여도 여기서 먼저
        // attachment[1], attachment[2]까지 전부 확인한다.
        // ============================================================

        for (index, provider) in attachments.enumerated() {

            guard provider.hasItemConformingToTypeIdentifier(
                      UTType.url.identifier
                  ) else {
                continue
            }

            NSLog("🔗 URL attachment 발견: attachment[\(index)]")

            provider.loadItem(
                forTypeIdentifier: UTType.url.identifier,
                options: nil
            ) { [weak self] item, error in

                guard let self = self else {
                    return
                }

                if let error = error {

                    NSLog("❌ URL load 실패 → Plain Text 검색: \(error)")

                    DispatchQueue.main.async {
                        self.processPlainTextAttachments(
                            attachments,
                            attributedContentText: attributedContentText
                        )
                    }

                    return
                }

                // ----------------------------------------------------
                // URL
                // ----------------------------------------------------

                if let url = item as? URL {

                    self.handleURL(url.absoluteString)

                    return
                }

                // ----------------------------------------------------
                // NSURL
                // ----------------------------------------------------

                if let nsurl = item as? NSURL,
                   let urlString = nsurl.absoluteString {

                    self.handleURL(urlString)

                    return
                }

                // ----------------------------------------------------
                // String으로 전달되는 경우도 대비
                // ----------------------------------------------------

                if let string = item as? String {

                    self.processText(string)

                    return
                }

                DispatchQueue.main.async {
                    self.processPlainTextAttachments(
                        attachments,
                        attributedContentText: attributedContentText
                    )
                }
            }

            // URL provider 하나만 처리하면 된다.
            // 하지만 위의 for문은 이미 모든 타입을 확인한 뒤 실행됨.
            return
        }

        // ============================================================
        // 4. URL attachment가 없으면 Plain Text 전체를 확인
        // ============================================================

        NSLog("⚠️ URL attachment 없음 → Plain Text 검색")

        processPlainTextAttachments(
            attachments,
            attributedContentText:
            extensionItem.attributedContentText?.string
        )
    }

    // ================================================================
    // Plain Text attachment 처리
    // ================================================================

    private func processPlainTextAttachments(
        _ attachments: [NSItemProvider],
        attributedContentText: String?
    ) {

        // URL이 없는 plain-text 때문에
        // attachment[1] 등을 놓치지 않도록
        // 모든 plain-text provider를 순서대로 확인한다.

        processPlainTextAt(
            attachments,
            index: 0,
            attributedContentText: attributedContentText
        )
    }

    private func processPlainTextAt(
        _ attachments: [NSItemProvider],
        index: Int,
        attributedContentText: String?
    ) {

        if index >= attachments.count {

            NSLog("⚠️ Plain Text attachment에서도 URL을 찾지 못함")

            // 마지막 fallback
            if let text = attributedContentText {

                NSLog(
                    "🔎 attributedContentText fallback 확인"
                )

                processText(text)

            } else {

                NSLog("❌ URL을 찾지 못함")
                showFailureAlert()
            }

            return
        }

        let provider = attachments[index]

        // Plain Text가 아니면 다음 attachment
        guard provider.hasItemConformingToTypeIdentifier(
                  UTType.plainText.identifier
              ) else {

            processPlainTextAt(
                attachments,
                index: index + 1,
                attributedContentText: attributedContentText
            )

            return
        }

        NSLog(
            "📝 Plain Text 확인: attachment[\(index)]"
        )

        provider.loadItem(
            forTypeIdentifier: UTType.plainText.identifier,
            options: nil
        ) { [weak self] item, error in

            guard let self = self else {
                return
            }

            if let error = error {

                NSLog(
                    "❌ Text load 실패: \(error)"
                )

                DispatchQueue.main.async {

                    self.processPlainTextAt(
                        attachments,
                        index: index + 1,
                        attributedContentText:
                        attributedContentText
                    )
                }

                return
            }

            guard let text = item as? String else {

                DispatchQueue.main.async {

                    self.processPlainTextAt(
                        attachments,
                        index: index + 1,
                        attributedContentText:
                        attributedContentText
                    )
                }

                return
            }

            // --------------------------------------------------------
            // URL이 있으면 성공
            // --------------------------------------------------------

            if let url = self.extractURL(from: text) {

                self.handleURL(url)

                return
            }

            // --------------------------------------------------------
            // URL이 없는 Instagram 안내 문구
            // → 저장하지 않고 다음 attachment 확인
            // --------------------------------------------------------

            NSLog(
                "⚠️ attachment[\(index)] Text에 URL 없음"
            )

            NSLog(
                "➡️ 다음 attachment 확인"
            )

            DispatchQueue.main.async {

                self.processPlainTextAt(
                    attachments,
                    index: index + 1,
                    attributedContentText:
                    attributedContentText
                )
            }
        }
    }

    // ================================================================
    // URL 추출
    // ================================================================

    private func extractURL(from text: String) -> String? {

        let pattern = #"https?://[^\s]+"#

        guard let regex = try? NSRegularExpression(
            pattern: pattern
        ) else {
            return nil
        }

        let range = NSRange(
            text.startIndex..<text.endIndex,
            in: text
        )

        guard let match = regex.firstMatch(
            in: text,
            range: range
        ) else {

            return nil
        }

        guard let urlRange = Range(
            match.range,
            in: text
        ) else {

            return nil
        }

        var url = String(text[urlRange])

        // 텍스트 끝에 붙을 수 있는 punctuation 제거
        url = url.trimmingCharacters(
            in: CharacterSet(
                charactersIn: ".,!?)]}"
            )
        )

        guard URL(string: url) != nil else {
            return nil
        }

        return url
    }

    // ================================================================
    // Text 처리
    // ================================================================

    private func processText(_ text: String) {

        NSLog("🔎 [processText] 텍스트 분석 시작")

        guard let url = extractURL(from: text) else {

            NSLog("⚠️ Text 내부에 URL 없음")

            // Instagram에서 전달하는
            // "@xxx님의 이 Instagram 게시물 보기"
            // 같은 안내 문구는 절대 저장하지 않는다.

            showFailureAlert()
            return
        }

        handleURL(url)
    }

    // ================================================================
    // URL 처리
    // ================================================================

    private func handleURL(_ url: String) {

        guard !url.isEmpty else {

            NSLog("❌ 빈 URL")
            showFailureAlert()
            return
        }

        if saveAddressToAppGroup(url) {
            registerOnServer(url)
        } else {
            showFailureAlert(
                message: "링크를 저장하지 못했어요. 다시 공유해 주세요."
            )
        }
    }

    // ================================================================
    // App Group 저장
    // ================================================================

    /// 앱을 열기 전에 여러 번 공유해도 모두 남도록 한 줄에 하나씩 이어 적는다.
    private func saveAddressToAppGroup(
        _ address: String
    ) -> Bool {

        NSLog("💾 App Group 저장")

        guard let containerURL =
        FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier:
            "group.com.kimmyungjong.fluttertrip"
        ) else {

            NSLog("❌ App Group 경로 실패")
            return false
        }

        let fileURL = containerURL
        .appendingPathComponent(
            "shared_address.txt"
        )

        do {

            var lines: [String] = []

            // 파일이 있는데 읽지 못하면 덮어쓰지 않고 실패로 처리한다.
            if FileManager.default.fileExists(atPath: fileURL.path) {

                lines = try String(contentsOf: fileURL, encoding: .utf8)
                .components(separatedBy: .newlines)
                .filter { !$0.isEmpty }
            }

            if !lines.contains(address) {
                lines.append(address)
            }

            try lines.joined(separator: "\n").write(
                to: fileURL,
                atomically: true,
                encoding: .utf8
            )

            NSLog("✅ 저장 완료")
            NSLog("📄 파일: \(fileURL.path)")
            return true

        } catch {

            NSLog("❌ 저장 실패: \(error)")
            return false
        }
    }

    // ================================================================
    // 서버 등록
    // ================================================================

    private static let keychainItem: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "tripnest.link-share-key",
        kSecAttrAccount as String: "current",
        kSecAttrAccessGroup as String: "group.com.kimmyungjong.fluttertrip",
    ]

    /// 앱이 로그인할 때 키체인에 넣어 둔 링크 등록 전용 열쇠를 읽는다.
    private func shareKey() -> (key: String, url: URL)? {

        var item: CFTypeRef?
        let query = Self.keychainItem.merging(
            [kSecReturnData as String: true]
        ) { _, new in new }

        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = try? JSONDecoder().decode([String: String].self, from: data),
              let key = value["key"],
              let url = value["url"].flatMap(URL.init(string:)) else {
            return nil
        }

        return (key, url)
    }

    /// 서버가 받으면 적어 둔 링크를 지우고, 받지 못하면 남겨서 앱이 처리하게 한다.
    private func registerOnServer(_ address: String) {

        guard let share = shareKey() else {
            showSuccessAlert(registered: false)
            return
        }

        var request = URLRequest(url: share.url, timeoutInterval: 6)
        request.httpMethod = "POST"
        request.setValue("Bearer \(share.key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode([
            "action": "share",
            "id": UUID().uuidString.lowercased(),
            "url": address,
        ])

        URLSession.shared.dataTask(with: request) { [weak self] _, response, _ in

            let status = (response as? HTTPURLResponse)?.statusCode

            if status == 401 {
                // 더는 쓸 수 없는 열쇠다. 앱을 열면 새로 받는다.
                SecItemDelete(Self.keychainItem as CFDictionary)
            }

            if status == 202 {
                self?.removeAddressFromAppGroup(address)
            }

            self?.showSuccessAlert(registered: status == 202)
        }.resume()
    }

    private func removeAddressFromAppGroup(_ address: String) {

        guard let fileURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.com.kimmyungjong.fluttertrip"
        )?.appendingPathComponent("shared_address.txt"),
              let content = try? String(contentsOf: fileURL, encoding: .utf8) else {
            return
        }

        let lines = content.components(separatedBy: .newlines)
            .filter { !$0.isEmpty && $0 != address }

        if lines.isEmpty {
            try? FileManager.default.removeItem(at: fileURL)
        } else {
            try? lines.joined(separator: "\n")
                .write(to: fileURL, atomically: true, encoding: .utf8)
        }
    }

    // ================================================================
    // 결과 Alert
    // ================================================================

    private func showSuccessAlert(registered: Bool) {

        showAlert(
            title: "링크를 저장했어요",
            message: registered
                ? "앱을 열지 않아도 장소를 찾아 둘게요."
                : "TripNest를 열면 장소를 찾아 드려요.",
            closesItself: true
        )
    }

    private func showFailureAlert(
        message: String = "공유한 내용에서 링크를 찾지 못했어요."
    ) {

        showAlert(
            title: "공유하지 못했어요",
            message: message
        )
    }

    /// loadItem 콜백은 메인 스레드가 아닐 수 있고, viewDidLoad 도중에는
    /// 화면이 아직 붙지 않아 알림을 띄울 수 없으므로 항상 다음 메인 루프에서 띄운다.
    /// closesItself이면 누르지 않아도 잠시 뒤 닫혀 보던 앱으로 돌아간다.
    /// VoiceOver를 쓸 때는 끝까지 들을 수 있도록 확인 버튼을 남긴다.
    private func showAlert(
        title: String,
        message: String,
        closesItself: Bool = false
    ) {

        DispatchQueue.main.async { [weak self] in

            guard let self = self, !self.didFinish else {
                return
            }

            let alert = UIAlertController(
                title: title,
                message: message,
                preferredStyle: .alert
            )

            if closesItself && !UIAccessibility.isVoiceOverRunning {

                self.present(alert, animated: true)

                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in

                    alert.dismiss(animated: true) {
                        self?.finish()
                    }
                }

                return
            }

            alert.addAction(
                UIAlertAction(
                    title: "확인",
                    style: .default
                ) { [weak self] _ in

                    self?.finish()
                }
            )

            self.present(
                alert,
                animated: true
            )
        }
    }

    // ================================================================
    // 종료
    // ================================================================

    private func finish() {

        guard !didFinish else {
            return
        }

        didFinish = true

        NSLog("🏁 [SHARE EXTENSION] 종료")

        extensionContext?.completeRequest(
            returningItems: [],
            completionHandler: nil
        )
    }
}