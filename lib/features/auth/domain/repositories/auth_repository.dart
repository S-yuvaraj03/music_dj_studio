import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';

/// Contract for authentication + profile caching.
///
/// Implemented by [AuthRepositoryImpl] in the data layer, which combines
/// a Firebase-backed remote data source with a Hive-backed local cache.
/// BLoCs and UseCases only ever see this interface.
abstract interface class AuthRepository {
  /// Triggers Google SSO, creates/updates the Firestore user doc, and
  /// caches the resulting profile locally. Requires internet.
  Future<Result<UserProfile>> signInWithGoogle();

  /// Triggers Apple SSO (Sign in with Apple), creates/updates the
  /// Firestore user doc, and caches the resulting profile locally.
  /// Requires internet.
  Future<Result<UserProfile>> signInWithApple();

  /// Signs the current user out of Firebase Auth and clears their cached
  /// local profile (but not other cached profiles - a shared device may
  /// have more than one).
  Future<Result<void>> signOut();

  /// Reads the last-used cached profile from local storage, with no
  /// network call - this is what powers offline-after-first-login.
  /// Returns [CacheFailure] if no profile has ever been cached.
  Future<Result<UserProfile>> getCachedProfile();

  /// Returns every profile cached locally on this device, for the
  /// shared-device profile-select screen.
  Future<Result<List<UserProfile>>> getAllCachedProfiles();

  /// Marks [userId] as the active profile on this device without
  /// triggering a new SSO flow - used when switching between already
  /// signed-in profiles on a shared device.
  Future<Result<UserProfile>> switchToProfile(String userId);
}
