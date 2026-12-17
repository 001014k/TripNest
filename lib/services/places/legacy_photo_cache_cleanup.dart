import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 기존 Google 사진과 일반 썸네일이 같은 캐시를 사용했으므로 한 번 전체 비웁니다.
/// 사용자 원본 파일이나 앱의 장소 데이터는 삭제하지 않습니다.
class LegacyPhotoCacheCleanup {
  static const migrationKey = 'google-photo-cache-removed-v1';
  static Future<void> run(
      {Future<void> Function()? clearFiles,
      Future<void> Function()? clearUrls,
      SharedPreferences? preferences}) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    if (prefs.getBool(migrationKey) == true) return;
    await (clearUrls ??
        () async {
          if (Hive.isBoxOpen('photo_urls')) {
            await Hive.box('photo_urls').close();
          }
          await Hive.deleteBoxFromDisk('photo_urls');
        })();
    await (clearFiles ?? () => DefaultCacheManager().emptyCache())();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await prefs.setBool(migrationKey, true);
  }
}
