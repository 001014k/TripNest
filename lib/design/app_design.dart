import 'package:flutter/material.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'tripnest_tokens.dart';

/// 여행 테마 디자인 시스템
class AppDesign {
  // =============================================================
  // 1. 색상 팔레트
  // =============================================================

  // 배경색
  static const Color primaryBg = Color(0xFFFAFAFA);
  static const Color secondaryBg = Color(0xFFF5F5F6);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color bg = Color(0xFFF6F6F7);

  // 브랜드 컬러인
  static const Color primary = Color(0xFF222222);
  static const Color primaryDark = Color(0xFF151515);
  static const Color travelBlue = Color(0xFF4C4C50);
  static const Color travelGreen = Color(0xFF424246);
  static const Color travelOrange = Color(0xFF67676C);
  static const Color travelPurple = Color(0xFF737378);

  // 커뮤니티/저널 포인트 컬러 — 우표(postmark) 모티프에서 가져온 테라코타 톤.
  // 이 색은 "여행 이야기" 게시판에서만 제한적으로 사용해 포인트로 유지합니다.
  static const Color travelStamp = Color(0xFFB66B57);

  // 그라데이션용
  static const Color sunsetGradientStart = Color(0xFF303034);
  static const Color sunsetGradientEnd = Color(0xFF49494E);

  // 텍스트 컬러
  // 흰 배경(#FFFFFF)과 화면 배경(#F5F5F6) 모두에서 WCAG AA(4.5:1) 이상을
  // 유지하도록 보조 글자색을 정했습니다. 더 밝게 바꾸지 마세요.
  static const Color primaryText = Color(0xFF202023);
  static const Color secondaryText = Color(0xFF66666C); // 약 5.7:1
  static const Color subtleText = Color(0xFF707076); // 약 4.9:1
  static const Color whiteText = Colors.white;

  // 기타 컬러
  static const Color borderColor = Color(0xFFE8E8EB);
  static const Color lightGray = Color(0xFFF5F5F6);
  static const Color success = Color(0xFF4F8B68);
  static const Color label1 = Color(0xFF202023);
  static const Color label2 = Color(0xFF626269);
  static const Color label3 = subtleText;
  static const Color separator = Color(0xFFEEEEF0);

  // 홈 목업 전용 팔레트 — 화면에서 임의의 색상을 만들지 않고 이 토큰만 사용합니다.
  static const Color homeBackgroundTop = Color(0xFFF5F5F6);
  static const Color homeBackgroundBottom = Color(0xFFF5F5F6);
  static const Color homeSurface = Color(0xFFFFFFFF);
  static const Color homeSurfaceBorder = Color(0xFFE8E8EB);
  static const Color homeForeground = Color(0xFF202023);
  static const Color homeEyebrow = Color(0xFF6B6B71); // 약 5.3:1
  static const Color homeMutedText = homeEyebrow;
  static const Color homeNavigationText = homeEyebrow;
  static const Color homeMutedSurface = Color(0xFFF5F5F6);
  static const Color homeTagSurface = Color(0xFFF5F5F6);
  static const Color homeTagForeground = Color(0xFF202023);
  static const Color homeHeroStart = Color(0xFFF5F5F6);
  static const Color homeHeroEnd = Color(0xFFF5F5F6);
  static const Color homeMapIconStart = Color(0xFF353539);
  static const Color homeMapIconEnd = Color(0xFF353539);
  static const Color homeListIconStart = Color(0xFF353539);
  static const Color homeListIconEnd = Color(0xFF353539);
  static const Color homeLinkIconStart = Color(0xFF353539);
  static const Color homeLinkIconEnd = Color(0xFF353539);
  static const Color homeRestaurantTagSurface = Color(0xFFF5F5F6);
  static const Color homeRestaurantTagForeground = Color(0xFF202023);
  static const Color homePhotoTagSurface = Color(0xFFF5F5F6);
  static const Color homePhotoTagForeground = Color(0xFF202023);
  static const Color homeCafeTagSurface = Color(0xFFF5F5F6);
  static const Color homeCafeTagForeground = Color(0xFF202023);
  static const Color homeHotelTagSurface = Color(0xFFF5F5F6);
  static const Color homeHotelTagForeground = Color(0xFF202023);
  static const Color homeExhibitionTagSurface = Color(0xFFF5F5F6);
  static const Color homeExhibitionTagForeground = Color(0xFF202023);

  // =============================================================
  // 2. Radius (모서리 둥글기)
  // =============================================================
  static const Radius r12 = Radius.circular(14);
  static const Radius r14 = Radius.circular(16);
  static const Radius r16 = Radius.circular(18);
  static const Radius r40 = Radius.circular(40);

  static const double radiusSmall = 14;
  static const double radiusMedium = 18;
  static const double radiusLarge = 24;
  static const double radiusXL = 32;

  // =============================================================
  // 3. 간격 (Spacing)
  // =============================================================
  static const double spacing4 = 4;
  static const double spacing6 = 6;
  static const double spacing8 = 8;
  static const double spacing10 = 10;
  static const double spacing12 = 12;
  static const double spacing16 = 16;
  static const double spacing20 = 20;
  static const double spacing24 = 24;
  static const double spacing32 = 32;
  static const double spacing40 = 40;
  static const double spacing48 = 48;
  static const double spacing80 = 80;

  // =============================================================
  // 4. 텍스트 스타일
  // =============================================================
  // 자간은 크기별로 다르게 둡니다. 큰 제목은 글자 크기의 약 -2%로 좁히고,
  // 본문은 0, 작은 글자는 살짝 넓혀 읽기 쉽게 합니다.
  // 줄 간격은 크기와 반대로 갑니다. 큰 제목은 촘촘하게, 본문은 약 1.5로 둡니다.

  static const TextStyle headingXL = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: primaryText,
    letterSpacing: -0.6,
    height: 1.15,
  );

  static const TextStyle headingLarge = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: primaryText,
    letterSpacing: -0.55,
    height: 1.2,
  );

  static const TextStyle headingMedium = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: primaryText,
    letterSpacing: -0.35,
    height: 1.3,
  );

  static const TextStyle headingSmall = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: primaryText,
    letterSpacing: -0.2,
    height: 1.35,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: secondaryText,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: primaryText,
    height: 1.5,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: secondaryText,
    height: 1.4,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: subtleText,
    letterSpacing: 0.1,
    height: 1.4,
  );

  // 자주 쓰이는 스타일 (getter로 편의 제공)
  static TextStyle get title22 => const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        height: 1.25,
      );

  static TextStyle get body15 => const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: label1,
      );

  static TextStyle get caption11 => const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: label3,
        letterSpacing: 0.3,
      );

  // ---- 저널 스타일 (커뮤니티 게시판 등 스토리텔링 콘텐츠 전용) ----
  // 오버라인 라벨 ("TRAVEL JOURNAL" 등 화면 상단 소제목용)
  static const TextStyle overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: subtleText,
    letterSpacing: 1.4,
  );

  // 화면 타이틀급 세리프 스타일. 한글 지원을 위해 Noto Serif KR 사용.
  static TextStyle get journalTitle => GoogleFonts.notoSerifKr(
        fontSize: 22,
        color: primaryText,
        fontWeight: FontWeight.w500,
      );

  // 게시글 제목 등 카드 내부용 세리프 스타일
  static TextStyle get journalTitleSmall => GoogleFonts.notoSerifKr(
        fontSize: 16,
        color: primaryText,
        fontWeight: FontWeight.w500,
        height: 1.4,
      );

  // =============================================================
  // 5. 그림자 (Shadow)
  // =============================================================
  static final List<BoxShadow> softShadow = [
    BoxShadow(
      color: const Color(0xFF202020).withValues(alpha: 0.08),
      blurRadius: 18,
      offset: const Offset(0, 6),
      spreadRadius: -8,
    ),
  ];

  static final List<BoxShadow> elevatedShadow = [
    BoxShadow(
      color: const Color(0xFF202020).withValues(alpha: 0.12),
      blurRadius: 26,
      offset: const Offset(0, 10),
      spreadRadius: -8,
    ),
    BoxShadow(
      color: const Color(0xFF202020).withValues(alpha: 0.05),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  static final List<BoxShadow> glowShadow = [
    BoxShadow(
      color: primary.withValues(alpha: 0.16),
      blurRadius: 20,
      offset: const Offset(0, 8),
      spreadRadius: -8,
    ),
  ];

  // =============================================================
  // 6. 그라디언트
  // =============================================================
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primary],
  );

  static const LinearGradient sunsetGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [sunsetGradientStart, sunsetGradientEnd],
  );

  static const LinearGradient greenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primary],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [primaryBg, secondaryBg],
    stops: [0.0, 1.0],
  );

  /// 홈 화면 전용 배경. 카드가 흰색이어도 화면 전체는 세이지 그린으로 느껴집니다.
  static const LinearGradient homeBackgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [homeBackgroundTop, homeBackgroundBottom],
  );

  static const LinearGradient homeHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [homeHeroStart, homeHeroEnd],
  );

  static const Color homeActionSurface = homeMutedSurface;

  static const LinearGradient homeMapIconGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [homeMapIconStart, homeMapIconEnd],
  );

  static const LinearGradient homeListIconGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [homeListIconStart, homeListIconEnd],
  );

  static const LinearGradient homeLinkIconGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [homeLinkIconStart, homeLinkIconEnd],
  );

  static Color homeKeywordSurface(String keyword) {
    switch (keyword.trim()) {
      case '음식점':
        return homeRestaurantTagSurface;
      case '사진':
        return homePhotoTagSurface;
      case '카페':
        return homeCafeTagSurface;
      case '호텔':
        return homeHotelTagSurface;
      case '전시회':
        return homeExhibitionTagSurface;
      default:
        return homeTagSurface;
    }
  }

  static Color homeKeywordForeground(String keyword) {
    switch (keyword.trim()) {
      case '음식점':
        return homeRestaurantTagForeground;
      case '사진':
        return homePhotoTagForeground;
      case '카페':
        return homeCafeTagForeground;
      case '호텔':
        return homeHotelTagForeground;
      case '전시회':
        return homeExhibitionTagForeground;
      default:
        return homeTagForeground;
    }
  }

  /// Material 3 기반의 전역 테마입니다. 색과 모양은 [TN] 토큰을 씁니다.
  /// 화면에서 따로 꾸미지 않은 버튼·칩·입력창·메뉴도 같은 디자인으로 보이게 합니다.
  static ThemeData get lightTheme {
    const hi = Color(0xFFE8E8E9);
    const scrim = Color(0x5C1A1C1D);
    const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    final rounded =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(TN.radiusMd));
    final dialogShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(TN.radiusLg));
    OutlineInputBorder inputBorder(Color color, double width) =>
        OutlineInputBorder(
            borderRadius: BorderRadius.circular(TN.radiusMd),
            borderSide: BorderSide(color: color, width: width));
    // 켜졌을 때와 아닐 때의 색입니다. 못 누르는 상태는 옅게 보여 줍니다.
    WidgetStateProperty<Color> selectable(Color on, Color off) =>
        WidgetStateProperty.resolveWith((states) {
          final color = states.contains(WidgetState.selected) ? on : off;
          return states.contains(WidgetState.disabled)
              ? color.withValues(alpha: color.a * .38)
              : color;
        });

    final base = FlexThemeData.light(
      useMaterial3: true,
      colors: const FlexSchemeColor(
        primary: TN.primary,
        primaryContainer: TN.secondaryContainer,
        secondary: TN.primaryContainer,
        secondaryContainer: TN.secondaryContainer,
        tertiary: TN.primaryContainer,
        tertiaryContainer: TN.surfaceContainerLow,
        error: TN.error,
      ),
      scaffoldBackground: TN.canvas,
      subThemesData: const FlexSubThemesData(
        defaultRadius: TN.radiusMd,
        interactionEffects: true,
        useMaterial3Typography: true,
      ),
      textTheme: GoogleFonts.notoSansKrTextTheme().apply(
        bodyColor: TN.onSurface,
        displayColor: TN.onSurface,
      ),
    );
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: TN.primary,
        onPrimary: TN.onPrimary,
        primaryContainer: TN.secondaryContainer,
        onPrimaryContainer: TN.primaryContainer,
        secondaryContainer: TN.secondaryContainer,
        onSecondaryContainer: TN.primaryContainer,
        error: TN.error,
        onError: Colors.white,
        surface: TN.surface,
        onSurface: TN.onSurface,
        onSurfaceVariant: TN.onSurfaceVariant,
        surfaceContainerLowest: TN.surface,
        surfaceContainerLow: TN.surfaceContainerLow,
        surfaceContainerHighest: hi,
        outline: TN.outline,
        outlineVariant: TN.outlineVariant,
        surfaceTint: Colors.transparent,
      ),
      cardTheme: CardThemeData(
          color: TN.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TN.radiusLg),
              side: TN.hairline)),
      dividerTheme: const DividerThemeData(color: hi, thickness: 1),
      listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          minVerticalPadding: 12,
          iconColor: TN.onSurfaceVariant,
          textColor: TN.onSurface),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: TN.primary,
          foregroundColor: TN.onPrimary,
          elevation: 3,
          shape: StadiumBorder()),
      // 버튼: 높이 52 · 모서리 12 · 15/600
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: TN.primary,
              foregroundColor: TN.onPrimary,
              disabledBackgroundColor: TN.primary.withValues(alpha: .38),
              disabledForegroundColor: TN.onPrimary,
              minimumSize: const Size(64, 52),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: rounded,
              textStyle: buttonText)),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
              backgroundColor: TN.primary,
              foregroundColor: TN.onPrimary,
              disabledBackgroundColor: TN.primary.withValues(alpha: .38),
              disabledForegroundColor: TN.onPrimary,
              minimumSize: const Size(64, 52),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              elevation: 0,
              shape: rounded,
              textStyle: buttonText)),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              backgroundColor: TN.surface,
              foregroundColor: TN.onSurface,
              minimumSize: const Size(64, 52),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              side: TN.hairline,
              shape: rounded,
              textStyle: buttonText)),
      // 글자 버튼은 문장 옆에 놓이는 일이 많아 한 단계 작게 둡니다.
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
              foregroundColor: TN.primary,
              minimumSize: const Size(48, 48),
              shape: rounded,
              textStyle: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600))),
      checkboxTheme: CheckboxThemeData(
          fillColor: selectable(TN.primary, Colors.transparent),
          checkColor: const WidgetStatePropertyAll(TN.onPrimary),
          side: const BorderSide(color: TN.outline, width: 1.5),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
      radioTheme:
          RadioThemeData(fillColor: selectable(TN.primary, TN.outline)),
      switchTheme: SwitchThemeData(
          thumbColor: const WidgetStatePropertyAll(Colors.white),
          trackColor: selectable(TN.primary, TN.outlineVariant),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent)),
      // 칩: 높이 36 알약. 고른 칩은 색으로만 구분하고 체크 표시는 쓰지 않습니다.
      chipTheme: ChipThemeData(
          color: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? TN.primary : TN.surface),
          surfaceTintColor: Colors.transparent,
          showCheckmark: false,
          elevation: 0,
          pressElevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          side: WidgetStateBorderSide.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? const BorderSide(color: TN.primary)
                  : TN.hairline),
          shape: const StadiumBorder(),
          labelStyle: TextStyle(
              fontSize: 13,
              height: 20 / 13,
              fontWeight: FontWeight.w500,
              color: WidgetStateColor.resolveWith((states) =>
                  states.contains(WidgetState.selected)
                      ? TN.onPrimary
                      : TN.onSurfaceVariant))),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: TN.surface,
        hintStyle: const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
        labelStyle: TN.bodyMd,
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) =>
            TextStyle(
                color: states.contains(WidgetState.error)
                    ? TN.error
                    : states.contains(WidgetState.focused)
                        ? TN.primary
                        : TN.onSurfaceVariant)),
        prefixIconColor: TN.onSurfaceVariant,
        suffixIconColor: TN.onSurfaceVariant,
        errorStyle: const TextStyle(
            fontSize: 12, height: 17 / 12, color: TN.error),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: inputBorder(TN.outlineVariant, 1),
        enabledBorder: inputBorder(TN.outlineVariant, 1),
        disabledBorder: inputBorder(hi, 1),
        focusedBorder: inputBorder(TN.primary, 1.5),
        errorBorder: inputBorder(TN.error, 1.5),
        focusedErrorBorder: inputBorder(TN.error, 1.5),
      ),
      textSelectionTheme: TextSelectionThemeData(
          cursorColor: TN.primary,
          selectionColor: TN.primary.withValues(alpha: .2),
          selectionHandleColor: TN.primary),
      progressIndicatorTheme: ProgressIndicatorThemeData(
          color: TN.primary,
          linearTrackColor: hi,
          linearMinHeight: 3,
          borderRadius: BorderRadius.circular(2)),
      appBarTheme: const AppBarTheme(
        backgroundColor: TN.canvas,
        foregroundColor: TN.onSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: TN.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        barrierColor: scrim,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: dialogShape,
        titleTextStyle: TN.headlineSm,
        contentTextStyle: TN.bodyMd,
      ),
      // 위 모서리는 앱의 하단창이 모두 쓰는 28로 맞춥니다.
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: TN.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: TN.surface,
        modalBarrierColor: scrim,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        dragHandleColor: TN.outlineVariant,
        dragHandleSize: Size(32, 4),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: TN.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusMd),
            side: TN.hairline),
        textStyle: TN.bodyLg,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: TN.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: TN.surface,
        headerForegroundColor: TN.onSurface,
        shape: dialogShape,
        dividerColor: hi,
        todayBorder: const BorderSide(color: TN.primary),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: TN.surface,
        shape: dialogShape,
        hourMinuteShape: rounded,
        dayPeriodShape: rounded,
        dialBackgroundColor: TN.surfaceContainerLow,
        dialHandColor: TN.primary,
        entryModeIconColor: TN.onSurfaceVariant,
      ),
      // 스낵바 · 토스트 패턴: lib/widgets/common/app_snack.dart 의 appSnackBar 와 짝을 이뤄요.
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Color(0xFF2F3132),
        contentTextStyle:
            TextStyle(fontSize: 14, height: 20 / 14, color: Color(0xFFF0F1F2)),
        actionTextColor: Color(0xFFA0CDE1),
        closeIconColor: Color(0xFFF0F1F2),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        insetPadding: EdgeInsets.fromLTRB(20, 0, 20, 20),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
    );
  }

  /// shadcn_ui 컴포넌트가 앱 어디에서든 동일한 색과 둥글기를 사용하도록 합니다.
  static ShadThemeData get shadTheme => ShadThemeData(
        brightness: Brightness.light,
        colorScheme: const ShadGreenColorScheme.light(
          background: TN.canvas,
          foreground: TN.onSurface,
          card: TN.surface,
          cardForeground: TN.onSurface,
          popover: TN.surface,
          popoverForeground: TN.onSurface,
          primary: TN.primary,
          primaryForeground: TN.onPrimary,
          secondary: TN.surfaceContainerLow,
          secondaryForeground: TN.onSurface,
          muted: TN.surfaceContainerLow,
          mutedForeground: TN.onSurfaceVariant,
          accent: TN.secondaryContainer,
          accentForeground: TN.onSurface,
          destructive: TN.error,
          destructiveForeground: whiteText,
          border: TN.outlineVariant,
          input: TN.outlineVariant,
          ring: TN.primary,
          selection: TN.secondaryContainer,
        ),
        radius: BorderRadius.circular(TN.radiusMd),
      );
}
