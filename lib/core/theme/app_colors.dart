import 'package:flutter/material.dart';

/// Centralized color tokens.
///
/// No widget in this app should ever write `Color(0xFF...)` or
/// `Colors.something` directly. Every color used in the UI traces back to
/// a token defined here, or to a dynamic accent color derived from album
/// art at runtime (see `AlbumPaletteExtractor`, added with the Library
/// feature). This is what makes Light/Dark/AMOLED switching instant and
/// consistent app-wide.
abstract final class AppColors {
  // --- Light scheme base tokens ---
  static const Color lightSurface = Color(0xFFFAFAFB);
  static const Color lightBackground = Color(0xFFF3F3F6);
  static const Color lightOnSurface = Color(0xFF1B1B1F);

  // --- Dark scheme base tokens ---
  static const Color darkSurface = Color(0xFF1C1C22);
  static const Color darkBackground = Color(0xFF141418);
  static const Color darkOnSurface = Color(0xFFE7E7EA);

  // --- AMOLED scheme base tokens (true black for OLED battery savings) ---
  static const Color amoledSurface = Color(0xFF000000);
  static const Color amoledBackground = Color(0xFF000000);
  static const Color amoledOnSurface = Color(0xFFE7E7EA);

  // --- Default accent (used until album-art dynamic accent is derived) ---
  static const Color defaultAccent = Color(0xFF7C5CFF);

  // --- Semantic tokens (status colors, same across all theme modes) ---
  static const Color success = Color(0xFF34C759);
  static const Color error = Color(0xFFFF453A);
  static const Color warning = Color(0xFFFFB020);

  // --- Glassmorphism helper tokens ---
  static const double glassBlurSigma = 18.0;
  static const Color glassOverlayLight = Color(0x33FFFFFF);
  static const Color glassOverlayDark = Color(0x22FFFFFF);
}
