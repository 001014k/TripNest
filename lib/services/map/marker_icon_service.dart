import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/markers/place_keywords.dart';

class MarkerIconService {
  // 같은 모양의 핀을 매번 그리고 PNG로 바꾸지 않도록 앱 전체에서 결과를 재사용합니다.
  // 핀 종류는 (아이콘 × 선택 × 저장 배지 × 공유 배지) 수십 가지뿐이라 메모리 부담이 작아요.
  static final Map<String, Future<BitmapDescriptor>> _pinCache = {};
  // 클러스터 숫자는 종류가 많을 수 있어 최근 것 일부만 남깁니다.
  static final Map<String, Future<BitmapDescriptor>> _clusterCache = {};
  static const _clusterCacheLimit = 200;

  /// 캐시에 없으면 만들고, 만들다 실패하면 다음에 다시 그리도록 캐시에서 뺍니다.
  static Future<BitmapDescriptor> _cached(
      Map<String, Future<BitmapDescriptor>> cache,
      String key,
      Future<BitmapDescriptor> Function() draw) {
    final existing = cache[key];
    if (existing != null) return existing;
    final created = draw();
    cache[key] = created;
    created.catchError((Object _) {
      cache.remove(key);
      return BitmapDescriptor.defaultMarker;
    });
    return created;
  }

  /// 누른 핀을 강조할 때 쓰는 큰 핀입니다. 크기를 바꿀 수 없는 기본 핀이면 null이에요.
  static BitmapDescriptor? enlarged(BitmapDescriptor icon,
      {double factor = 1.4}) {
    if (icon is! BytesMapBitmap) return null;
    final width = icon.width, height = icon.height;
    if (width == null || height == null) return null;
    return BitmapDescriptor.bytes(icon.byteData,
        width: width * factor, height: height * factor);
  }

  Future<BitmapDescriptor>? _searchPin;

  Future<BitmapDescriptor> createSearchMarker() =>
      _searchPin ??= _drawSearchMarker();

  Future<BitmapDescriptor> _drawSearchMarker() async {
    const width = 40.0;
    const height = 48.0;
    final recorder = ui.PictureRecorder();
    // 지도에서 크게 강조해도 흐려지지 않도록 4배로 그립니다.
    final canvas = Canvas(recorder)..scale(4);
    final pin = Path()
      ..moveTo(20, 44)
      ..cubicTo(16, 38, 4, 28, 4, 20)
      ..cubicTo(4, 10, 11, 4, 20, 4)
      ..cubicTo(29, 4, 36, 10, 36, 20)
      ..cubicTo(36, 28, 24, 38, 20, 44)
      ..close();
    canvas.drawShadow(pin, const Color(0x55000000), 2, true);
    canvas.drawPath(pin, Paint()..color = Colors.white);
    canvas.drawPath(
        pin,
        Paint()
          ..color = const Color(0xFF111111)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8);
    canvas.drawCircle(
        const Offset(20, 20), 5, Paint()..color = const Color(0xFF222222));
    final picture = recorder.endRecording();
    final image = await picture.toImage(160, 192);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List(),
        width: width, height: height);
  }

  Future<BitmapDescriptor> createClusterMarker(int size, String text) {
    if (_clusterCache.length >= _clusterCacheLimit) _clusterCache.clear();
    return _cached(
        _clusterCache, '$size|$text', () => _drawClusterMarker(size, text));
  }

  /// 여행 리스트의 방문 순서를 적은 핀입니다. 묶음 핀과 헷갈리지 않게 색을 다르게 합니다.
  ///
  /// 겹친 장소는 '5·6'처럼 함께 적으며, 글자가 길면 옆으로만 늘어납니다.
  Future<BitmapDescriptor> createRouteMarker(String label) {
    if (_clusterCache.length >= _clusterCacheLimit) _clusterCache.clear();
    return _cached(_clusterCache, 'route|$label',
        () => _drawClusterMarker(36, label, color: const Color(0xFF003747)));
  }

  Future<BitmapDescriptor> _drawClusterMarker(int size, String text,
      {Color color = const Color(0xFF222222)}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(3);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size / 3,
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    )..layout();
    // 두 자리 숫자까지는 원이고, 더 길면 양 끝이 둥근 알약 모양이 됩니다.
    final width = math.max(size, (painter.width + 20).ceil());
    final outer = Rect.fromLTWH(0, 0, width.toDouble(), size.toDouble());
    canvas.drawRRect(
        RRect.fromRectAndRadius(outer, Radius.circular(size / 2)),
        Paint()..color = Colors.white);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            outer.deflate(2), Radius.circular(size / 2 - 2)),
        Paint()..color = color);
    painter.paint(
      canvas,
      Offset(width / 2 - painter.width / 2, size / 2 - painter.height / 2),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(width * 3, size * 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    // PNG로 바꾼 뒤에는 원본 이미지가 필요 없으므로 바로 해제합니다.
    image.dispose();
    picture.dispose();
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List(),
        width: width.toDouble(), height: size.toDouble());
  }

  Future<BitmapDescriptor> createKeywordMarker(String keyword) =>
      createCustomMarkerImage(placeMarkerAsset(keyword), 48, 52,
          selected: true);

  Future<BitmapDescriptor> createCustomMarkerImage(
      String imagePath, int width, int height,
      {bool? selected, bool saved = false, bool shared = false}) async {
    final key = imagePath.toLowerCase();
    final IconData icon;
    if (key.contains('cafe')) {
      icon = Icons.local_cafe;
    } else if (key.contains('hotel')) {
      icon = Icons.hotel;
    } else if (key.contains('restaurant')) {
      icon = Icons.restaurant;
    } else if (key.contains('photo')) {
      icon = Icons.camera_alt;
    } else if (key.contains('exhibition')) {
      icon = Icons.image_outlined;
    } else if (key.contains('nature')) {
      icon = Icons.park_outlined;
    } else if (key.contains('landmark')) {
      icon = Icons.account_balance_outlined;
    } else if (key.contains('shopping')) {
      icon = Icons.shopping_bag_outlined;
    } else if (key.contains('activity')) {
      icon = Icons.local_activity_outlined;
    } else {
      icon = Icons.place;
    }
    final dark = selected ?? false;
    // 출력 크기는 항상 48×52로 같아서, 모양을 정하는 값만 키로 씁니다.
    return _cached(_pinCache, '${icon.codePoint}|$dark|$saved|$shared',
        () => _drawPin(icon, dark: dark, saved: saved, shared: shared));
  }

  Future<BitmapDescriptor> _drawPin(IconData icon,
      {required bool dark, required bool saved, required bool shared}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // 고밀도 화면에서 크게 강조해도 윤곽이 선명하도록 4배 크기로 렌더링합니다.
    canvas.scale(4);
    final pin = Path()
      ..moveTo(24, 45)
      ..cubicTo(21, 42, 19, 38, 17, 37)
      ..cubicTo(7, 34, 5, 27, 6, 20)
      ..cubicTo(7, 10, 14, 5, 24, 5)
      ..cubicTo(34, 5, 41, 12, 42, 21)
      ..cubicTo(43, 29, 38, 35, 31, 38)
      ..cubicTo(29, 40, 27, 43, 24, 45)
      ..close();
    canvas.drawShadow(pin, Colors.black.withValues(alpha: 0.32), 4, true);
    canvas.drawPath(
        pin, Paint()..color = dark ? const Color(0xFF222222) : Colors.white);
    canvas.drawPath(
        pin,
        Paint()
          ..color = const Color(0x12000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5);
    final painter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
                fontFamily: icon.fontFamily,
                package: icon.fontPackage,
                fontSize: 20,
                color: dark ? Colors.white : const Color(0xFF222222))))
      ..layout();
    painter.paint(
        canvas, Offset(24 - painter.width / 2, 23 - painter.height / 2));
    for (final entry in [
      if (saved) Icons.bookmark_rounded,
      if (shared) Icons.people_rounded
    ].asMap().entries) {
      final center = Offset(entry.key == 0 ? 38 : 10, 10);
      canvas.drawCircle(center, 9, Paint()..color = const Color(0xFF222222));
      canvas.drawCircle(
          center,
          9,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
      final badge = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
              text: String.fromCharCode(entry.value.codePoint),
              style: TextStyle(
                  fontFamily: entry.value.fontFamily,
                  fontSize: 11,
                  color: Colors.white)))
        ..layout();
      badge.paint(canvas, center - Offset(badge.width / 2, badge.height / 2));
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(192, 208);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List(),
        width: 48, height: 52);
  }
}
