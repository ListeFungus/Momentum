import 'package:flutter/material.dart';

/// Shared visual foundations for the existing Material 3 interface.
abstract final class MomentumSpacing {
  static const double compact = 8;
  static const double page = 16;
  static const double section = 24;

  static EdgeInsets formInsets(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width > 768 ? (width - 720) / 2 : page;
    return EdgeInsets.symmetric(horizontal: horizontal, vertical: section);
  }
}

abstract final class MomentumTheme {
  static ThemeData dark() {
    const background = Color(0xFF14191C);
    const foreground = Color(0xFFEEF2F1);
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF94D0B1),
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: foreground,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          fontFamily: 'Roboto',
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondaryContainer,
        height: 72,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: MomentumSpacing.page,
          vertical: 14,
        ),
      ),
    );
  }

  static ThemeData light() {
    const background = Color(0xFFF4F1EC);
    const foreground = Color(0xFF263B47);
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF426B7C),
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: foreground,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          fontFamily: 'Roboto',
        ),
      ),
      cardTheme: CardTheme(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: MomentumSpacing.page,
          vertical: 14,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondaryContainer,
        height: 72,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
      ),
    );
  }
}
