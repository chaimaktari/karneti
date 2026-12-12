import 'package:material_ui/material_ui.dart';

/// Tokens from Design Book V2, p. 2 (DESIGN.md is not in the repo).
abstract final class KColors {
  static const primary = Color(0xFF176B4B);
  static const primaryDeep = Color(0xFF104B37);
  static const cream = Color(0xFFF5F7F3);
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF172C24);
  static const danger = Color(0xFFAA3435);
  static const warning = Color(0xFF80530E);
}

abstract final class KSizes {
  static const tap = 48.0;
  static const button = 56.0;
  static const radius = 16.0;
  static const gap = 16.0;
  static const railBreakpoint = 840.0;
}

ThemeData buildTheme({bool arabic = false}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: KColors.primary,
    primary: KColors.primary,
    onPrimary: KColors.white,
    surface: KColors.white,
    onSurface: KColors.ink,
    error: KColors.danger,
  );
  final family = arabic ? 'NotoSansArabic' : 'Lato';
  final fallback = [arabic ? 'Lato' : 'NotoSansArabic'];
  final base = Typography.blackMountainView
      .apply(
        bodyColor: KColors.ink,
        displayColor: KColors.ink,
        fontFamily: family,
        fontFamilyFallback: fallback,
      )
      .copyWith(
        bodyLarge: const TextStyle(fontSize: 16),
        bodyMedium: const TextStyle(fontSize: 16),
      );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(KSizes.radius),
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: family,
    fontFamilyFallback: fallback,
    textTheme: base.apply(
      bodyColor: KColors.ink,
      displayColor: KColors.ink,
      fontFamily: family,
      fontFamilyFallback: fallback,
    ),
    scaffoldBackgroundColor: KColors.cream,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: const AppBarTheme(
      backgroundColor: KColors.cream,
      foregroundColor: KColors.ink,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: KColors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: shape,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: KColors.primary,
        foregroundColor: KColors.white,
        minimumSize: const Size.fromHeight(KSizes.button),
        shape: shape,
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: KColors.primary,
        minimumSize: const Size.fromHeight(KSizes.button),
        shape: shape,
        side: const BorderSide(color: KColors.primary, width: 1.5),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: KColors.primaryDeep,
        minimumSize: const Size(KSizes.tap, KSizes.tap),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KColors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KSizes.radius),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: KColors.white,
      indicatorColor: Color(0xFFD6E9DF),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: KColors.white,
      indicatorColor: Color(0xFFD6E9DF),
    ),
  );
}
