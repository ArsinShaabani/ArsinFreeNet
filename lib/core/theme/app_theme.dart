import 'package:flutter/material.dart';
import '../../models/app_settings.dart';

class AppTheme {
  AppTheme._();

  // Hiddify-inspired modern emerald/indigo palette
  static const Color primaryIndigo = Color(0xFF5B6CFF);
  static const Color connectedEmerald = Color(0xFF10B981);
  static const Color accentCyan = Color(0xFF06B6D4);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color dangerRose = Color(0xFFEF4444);

  static const Color darkBg = Color(0xFF0F131F);
  static const Color darkSurface = Color(0xFF171C2D);
  static const Color darkCard = Color(0xFF1E2538);

  static const Color amoledBg = Color(0xFF000000);
  static const Color amoledSurface = Color(0xFF0B0E14);
  static const Color amoledCard = Color(0xFF141824);

  static ThemeData buildTheme({
    required AppThemeOption option,
    required Brightness platformBrightness,
    required bool isPersian,
  }) {
    final fontFamily = isPersian ? 'Vazirmatn' : null;
    final effectiveOption = option == AppThemeOption.system
        ? (platformBrightness == Brightness.dark
            ? AppThemeOption.dark
            : AppThemeOption.light)
        : option;

    switch (effectiveOption) {
      case AppThemeOption.light:
        return _lightTheme(fontFamily);
      case AppThemeOption.amoled:
        return _darkTheme(
          fontFamily: fontFamily,
          bg: amoledBg,
          surface: amoledSurface,
          card: amoledCard,
        );
      case AppThemeOption.dark:
      case AppThemeOption.system:
        return _darkTheme(
          fontFamily: fontFamily,
          bg: darkBg,
          surface: darkSurface,
          card: darkCard,
        );
    }
  }

  static ThemeData _darkTheme({
    required String? fontFamily,
    required Color bg,
    required Color surface,
    required Color card,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryIndigo,
      brightness: Brightness.dark,
      primary: primaryIndigo,
      secondary: connectedEmerald,
      tertiary: accentCyan,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: bg,
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.07),
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: primaryIndigo.withValues(alpha: 0.22),
        selectedIconTheme: const IconThemeData(color: primaryIndigo),
        unselectedIconTheme: IconThemeData(
          color: Colors.white.withValues(alpha: 0.6),
        ),
        selectedLabelTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: Colors.white.withValues(alpha: 0.6),
          fontSize: 12,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primaryIndigo.withValues(alpha: 0.22),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: fontFamily, fontSize: 12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryIndigo, width: 1.8),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primaryIndigo.withValues(alpha: 0.25),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.08),
        thickness: 1,
      ),
    );
  }

  static ThemeData _lightTheme(String? fontFamily) {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryIndigo,
      brightness: Brightness.light,
      primary: primaryIndigo,
      secondary: connectedEmerald,
      tertiary: accentCyan,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: const Color(0xFFF4F6FB),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF0F172A),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.12)),
        ),
      ),
    );
  }
}
