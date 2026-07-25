/// Contract for getting the currently-active profile's ID.
///
/// Implemented by the Auth feature (`AuthCurrentUserProviderImpl`) and
/// consumed abstractly by any feature that needs to scope data per-user
/// (Playlists, Favorites, Recently Played, Most Played) - this avoids
/// those features depending on Auth's concrete Hive/Firebase classes
/// directly, keeping feature modules independent per our Clean
/// Architecture rules.
abstract interface class CurrentUserProvider {
  /// Returns the active profile's userId, or null if no profile is
  /// signed in (should not normally happen past the Splash/Login gate,
  /// but callers must handle it defensively).
  Future<String?> getCurrentUserId();
}
