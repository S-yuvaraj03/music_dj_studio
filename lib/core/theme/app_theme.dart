import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:music_dj_studio/core/theme/app_colors.dart';
import 'package:music_dj_studio/core/theme/app_theme_mode.dart';

/// Single source of truth for building [ThemeData] across the whole app.
///
/// Widgets never construct [ThemeData] or read [AppColors] directly for
/// styling decisions - they read `Theme.of(context)`. This is what lets
/// theme switching (Settings feature, Day 13) and dynamic accent-from-
/// album-art (Player feature) apply instantly, app-wide, with zero
/// per-widget changes.
abstract final class AppTheme {
  static ThemeData themeFor(
    AppThemeMode mode, {
    Color? dynamicAccent,
  }) {
    final Color accent = dynamicAccent ?? AppColors.defaultAccent;

    final ColorScheme scheme = switch (mode) {
      AppThemeMode.light => ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.light,
          surface: AppColors.lightSurface,
        ),
      AppThemeMode.dark => ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          surface: AppColors.darkSurface,
        ),
      AppThemeMode.amoled => ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          surface: AppColors.amoledSurface,
        ),
    };

    final Color scaffoldBg = switch (mode) {
      AppThemeMode.light => AppColors.lightBackground,
      AppThemeMode.dark => AppColors.darkBackground,
      AppThemeMode.amoled => AppColors.amoledBackground,
    };

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: GoogleFonts.interTextTheme(
        mode.isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}
