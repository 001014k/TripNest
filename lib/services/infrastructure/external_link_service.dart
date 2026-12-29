import 'package:url_launcher/url_launcher.dart';

/// 외부 앱(지도, 브라우저, 스토어)을 여는 플랫폼 계층입니다.
/// ViewModel이 url_launcher에 직접 의존하지 않도록 감쌉니다.
class ExternalLinkService {
  const ExternalLinkService();

  Future<bool> canOpen(Uri uri) => canLaunchUrl(uri);

  /// 외부 앱으로 엽니다. 열지 못하면 false를 돌려줍니다.
  Future<bool> open(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  /// 앱 링크를 열고, 앱이 없으면 설치 페이지를 엽니다.
  Future<void> openOrInstall(Uri appUri, Uri installUri) async {
    if (!await open(appUri)) await open(installUri);
  }
}
