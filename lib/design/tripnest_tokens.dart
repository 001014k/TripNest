import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// TripNest Clean Minimal 디자인 토큰입니다.
///
/// 밝은 캔버스 위에 1px 헤어라인 카드와 딥 미네랄 틸 포인트를 사용합니다.
/// 한글 UI 텍스트는 앱 기본 한글 폰트를 유지하고, 로고·숫자에만
/// Instrument Serif / Source Code Pro 를 사용합니다(한글 글리프가 없기 때문).
abstract final class TN {
  // 색상
  static const canvas = Color(0xFFF9F9FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceContainerLow = Color(0xFFF3F3F5);
  static const primary = Color(0xFF003747);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFF1F4E5F);
  static const secondaryContainer = Color(0xFFD1E2EB);
  static const onSurface = Color(0xFF1A1C1D);
  static const onSurfaceVariant = Color(0xFF41484B);
  static const outline = Color(0xFF71787C);
  static const outlineVariant = Color(0xFFC1C7CC);
  static const error = Color(0xFFBA1A1A);
  static const starGold = Color(0xFFD97706);

  // 간격 (8px 단위)
  static const pageMargin = 20.0;
  static const sectionGap = 28.0;
  static const cardPadding = 16.0;

  // 모서리 둥글기
  static const radiusLg = 16.0;
  static const radiusMd = 12.0;

  // 움직임 — 바운스 없이 짧고 차분하게 움직입니다.
  static const stateChange = Duration(milliseconds: 120);
  static const surfaceEnter = Duration(milliseconds: 240);
  static const surfaceExit = Duration(milliseconds: 160);
  static const enterCurve = Cubic(0.2, 0, 0, 1);

  static const hairline = BorderSide(color: outlineVariant);

  static BoxDecoration card({double radius = radiusLg}) => BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: outlineVariant));

  // 글꼴
  static TextStyle logo({Color color = onSurface}) =>
      GoogleFonts.instrumentSerif(
          fontSize: 28, height: 34 / 28, letterSpacing: -0.5, color: color);

  static const headlineLg = TextStyle(
      fontSize: 26,
      height: 32 / 26,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: onSurface);
  static const headlineMd = TextStyle(
      fontSize: 20,
      height: 26 / 20,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: onSurface);
  static const headlineSm = TextStyle(
      fontSize: 17,
      height: 23 / 17,
      fontWeight: FontWeight.w600,
      color: onSurface);
  static const titleMd = TextStyle(
      fontSize: 15,
      height: 21 / 15,
      fontWeight: FontWeight.w600,
      color: onSurface);
  static const bodyLg =
      TextStyle(fontSize: 15, height: 22 / 15, color: onSurface);
  static const bodyMd =
      TextStyle(fontSize: 14, height: 20 / 14, color: onSurfaceVariant);
  static const bodySm =
      TextStyle(fontSize: 12, height: 17 / 12, color: onSurfaceVariant);
  static const labelLg =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: onSurface);
  static const labelMd = TextStyle(
      fontSize: 12, fontWeight: FontWeight.w500, color: onSurfaceVariant);

  /// 시간(HH:MM)은 고정폭 숫자로 정렬합니다.
  static TextStyle monoMd({Color color = onSurface}) =>
      GoogleFonts.sourceCodePro(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()]);
}
