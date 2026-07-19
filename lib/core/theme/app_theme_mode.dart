/// The three theme modes the app supports.
///
/// Kept as its own enum (rather than reusing Flutter's [ThemeMode] directly)
/// because AMOLED is a distinct visual mode (true-black backgrounds for
/// battery savings), not just "dark mode" - the mapping to Flutter's
/// [ThemeMode] happens once, centrally, in [AppTheme].
enum AppThemeMode {
  light,
  dark,
  amoled;

  bool get isDark => this == AppThemeMode.dark || this == AppThemeMode.amoled;
}
