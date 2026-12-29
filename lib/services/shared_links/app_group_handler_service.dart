import 'package:flutter/services.dart';

typedef SharedAddress = ({String url, String text});

class SharedAppGroupHandler {
  static const MethodChannel _channel =
      MethodChannel('com.fluttertrip.appgroup');

  /// 앱을 열기 전에 공유한 링크를 공유한 순서대로 모두 꺼내고 파일을 비웁니다.
  /// Share Extension은 링크를 한 줄에 하나씩 이어 적습니다.
  static Future<List<SharedAddress>> takeSharedAddresses() async {
    final sharedText = await _channel.invokeMethod<String>('getSharedAddress');
    if (sharedText == null || sharedText.isEmpty) return const [];

    await _channel.invokeMethod('clearSharedAddress');
    final addresses = <String, SharedAddress>{};
    for (final line in sharedText.split('\n')) {
      for (final match in RegExp(r'https?://[^\s]+').allMatches(line)) {
        final url = match.group(0)!.replaceFirst(RegExp(r'[)\],.!]+$'), '');
        addresses.putIfAbsent(url, () => (url: url, text: line.trim()));
      }
    }
    return addresses.values.toList();
  }
}
