import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ChipColors {
  static const int alpha = 245;
  static const int _alphaMask = (alpha & 0xFF) << 24;

  static const Color red    = Color(_alphaMask | 0xD20A0A); // 0
  static const Color yellow = Color(_alphaMask | 0xFAB400); // 1
  static const Color green  = Color(_alphaMask | 0x0AD20A); // 2
  static const Color cyan   = Color(_alphaMask | 0x0AD2D2); // 3
  static const Color blue   = Color(_alphaMask | 0x1212FF); // 4
  static const Color pink   = Color(_alphaMask | 0xD20AD2); // 5
  static const Color grey   = Color(_alphaMask | 0x6E6E6E); // 6
  static const Color brown  = Color(_alphaMask | 0x912D2D); // 7
  static const Color olive  = Color(_alphaMask | 0x91912D); // 8
  static const Color moss   = Color(_alphaMask | 0x2D912D); // 9
  static const Color teal   = Color(_alphaMask | 0x2D9191); // 10
  static const Color indigo = Color(_alphaMask | 0x3434AA); // 11
  static const Color purple = Color(_alphaMask | 0x912D91); // 12
  static const Color black  = Color(_alphaMask | 0x2D2D2D); // 13+ (fallback)

  static const List<Color> all = [
    red,
    yellow,
    green,
    cyan,
    blue,
    pink,
    grey,
    brown,
    olive,
    moss,
    teal,
    indigo,
    purple,
  ];

  static Color byIndex(int index) {
    if (index >= 0 && index < all.length) {
      return all[index];
    }
    return black;
  }
}

class AppColorPalette {
  final Color seed;
  final Color surface;
  final Color elevatedSurface;
  final Color dialogBackground;
  final Color? dialogBorder;
  final Color boardOuterBorder;
  final Color boardCellBorder;
  final Color startGridBorder;
  final Color selectionCursorBorder;
  final Color emptyCellCoordinate;
  final Color activeRoleBackground;
  final Color activeRoleForeground;
  final Color winnerRoleBackground;
  final Color looserRoleBackground;
  final Color finalRoleForeground;
  final Color roleChipShadow;
  final Color progressTrackBackground;
  final Color aiProgressTrackBackground;
  final Color settingsAccent;
  final Color takeActionDotBorder;
  final Color tooltipBackground;
  final Color tooltipForeground;
  final Color subtitleText;
  final Color matchListItemBorder;
  final Color matchItemSelectedBackground;
  final Color notificationDotActive;
  final Color notificationDotInactive;

  const AppColorPalette({
    required this.seed,
    required this.surface,
    required this.elevatedSurface,
    required this.dialogBackground,
    required this.dialogBorder,
    required this.boardOuterBorder,
    required this.boardCellBorder,
    required this.startGridBorder,
    required this.selectionCursorBorder,
    required this.emptyCellCoordinate,
    required this.activeRoleBackground,
    required this.activeRoleForeground,
    required this.winnerRoleBackground,
    required this.looserRoleBackground,
    required this.finalRoleForeground,
    required this.roleChipShadow,
    required this.progressTrackBackground,
    required this.aiProgressTrackBackground,
    required this.settingsAccent,
    required this.takeActionDotBorder,
    required this.tooltipBackground,
    required this.tooltipForeground,
    required this.subtitleText,
    required this.matchListItemBorder,
    required this.matchItemSelectedBackground,
    required this.notificationDotActive,
    required this.notificationDotInactive,
  });
}

class AppColors {
  static const Color dialogBg = Color(0xFF2E1B1A);

  static const AppColorPalette light = AppColorPalette(
    seed: Colors.brown,
    surface: Color(0xFFEFEBE9),                   // Colors.brown[50]
    elevatedSurface: Color(0xFFF7F4F2),
    dialogBackground: dialogBg,
    dialogBorder: null,
    boardOuterBorder: Color(0xFF000000),          // Colors.black
    boardCellBorder: Color(0x50000000),           // Colors.black.withAlpha(80)
    startGridBorder: Color(0xFF000000),           // Colors.black
    selectionCursorBorder: Color(0xFF000000),     // Colors.black
    emptyCellCoordinate: Color(0xFFBDBDBD),       // Colors.grey[400]
    activeRoleBackground: dialogBg,
    activeRoleForeground: Color(0xFFFFFFFF),      // Colors.white
    winnerRoleBackground: Colors.lightGreenAccent,
    looserRoleBackground: Colors.redAccent,
    finalRoleForeground: Color(0xFF000000),       // Colors.black
    roleChipShadow: Color(0xFF000000),            // Colors.black
    progressTrackBackground: Color(0xFFD7CCC8),   // Colors.brown[100]
    aiProgressTrackBackground: Color(0xFFE0E0E0), // Colors.grey[300]
    settingsAccent: Color(0xFF4E342E),            // Colors.brown[800]
    takeActionDotBorder: Color(0xFF000000),       // Colors.black
    tooltipBackground: Color(0xFFFFFFFF),         // Colors.white
    tooltipForeground: Color(0xFF000000),         // Colors.black
    subtitleText: Color(0xFF9E9E9E),              // Colors.grey[500]
    matchListItemBorder: Color(0xFF000000),       // Colors.black
    matchItemSelectedBackground: Color(0xFFDEDEE6),
    notificationDotActive: Colors.brown,
    notificationDotInactive: Colors.grey,
  );

  static const AppColorPalette dark = AppColorPalette(
    seed: Colors.brown,
    surface: Color(0xFF1B1412),                   // Deep warm espresso
    elevatedSurface: Color(0xFF261C19),           // Warm walnut
    dialogBackground: dialogBg,                   // #2E1B1A
    dialogBorder: Color(0xFF4E3A34),              // Subtle warm border
    boardOuterBorder: Color(0xFFA1887F),          // Colors.brown[300]
    boardCellBorder: Color(0x42D7CCC8),           // Warm light brown (~26% alpha)
    startGridBorder: Color(0x55D7CCC8),           // Warm light brown (~33% alpha)
    selectionCursorBorder: Color(0xFFEFEBE9),     // Warm cream
    emptyCellCoordinate: Color(0xFF8D6E63),       // Muted warm taupe (brown[400])
    activeRoleBackground: Color(0xFF5D4037),      // Elevated warm walnut (brown[700])
    activeRoleForeground: Color(0xFFFFFFFF),      // Colors.white
    winnerRoleBackground: Colors.lightGreenAccent,
    looserRoleBackground: Colors.redAccent,
    finalRoleForeground: Color(0xFF000000),       // Colors.black
    roleChipShadow: Color(0xDD000000),            // Colors.black87
    progressTrackBackground: Color(0xFF3A2B27),   // Deep muted brown
    aiProgressTrackBackground: Color(0xFF3A2B27), // Deep muted brown
    settingsAccent: Color(0xFFBCAAA4),            // Colors.brown[200]
    takeActionDotBorder: Color(0xFFEFEBE9),       // Warm cream
    tooltipBackground: dialogBg,                  // #2E1B1A
    tooltipForeground: Color(0xFFEFEBE9),         // Warm cream text
    subtitleText: Color(0xFFA1887F),              // Warm muted brown
    matchListItemBorder: Color(0x55D7CCC8),       // Warm light brown (~33% alpha)
    matchItemSelectedBackground: Color(0xFF332622), // Slightly brighter warm espresso
    notificationDotActive: Color(0xFFBCAAA4),     // Colors.brown[200]
    notificationDotInactive: Color(0xFF5D4037),   // Colors.brown[700]
  );

  static AppColorPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  static ThemeData buildLightTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: light.seed,
        brightness: Brightness.light,
        surface: light.surface,
      ),
    );
  }

  static ThemeData buildDarkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: dark.seed,
        brightness: Brightness.dark,
        surface: dark.surface,
        surfaceContainerLow: dark.elevatedSurface,
        surfaceContainer: dark.elevatedSurface,
      ),
    );
  }

  static SystemUiOverlayStyle systemUiOverlayStyle(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: isDark ? dark.surface : light.surface,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );
  }
}
