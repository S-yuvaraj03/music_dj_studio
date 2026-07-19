/// App-wide constants. Every "magic number" used in more than one place
/// belongs here, not inline in a widget or use case.
abstract final class AppConstants {
  // --- Spacing (8pt grid system) ---
  static const double spacingXs = 4;
  static const double spacingSm = 8;
  static const double spacingMd = 16;
  static const double spacingLg = 24;
  static const double spacingXl = 32;

  // --- Radii ---
  static const double radiusSm = 12;
  static const double radiusMd = 20;
  static const double radiusLg = 28;

  // --- Durations ---
  static const Duration animFast = Duration(milliseconds: 150);
  static const Duration animMedium = Duration(milliseconds: 300);
  static const Duration animSlow = Duration(milliseconds: 500);

  // --- Business rules (from locked spec) ---
  static const int minTrackDurationSeconds = 10;
  static const int maxMixTimelineSongs = 5;
  static const int eqBandCount = 10;

  // --- Performance targets ---
  static const Duration coldStartTarget = Duration(seconds: 2);
  static const Duration libraryLoadTarget = Duration(milliseconds: 500);
}
