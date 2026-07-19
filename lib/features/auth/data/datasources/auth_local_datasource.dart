import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/auth/data/models/user_profile_hive_model.dart';

/// Box name for cached profiles. Centralized here so it's the single
/// place that changes if we ever need to migrate/rename the box.
const String profilesBoxName = 'cached_user_profiles';

/// Key (inside a small settings box) storing which cached profile is
/// currently "active" on this device.
const String activeProfileSettingsBoxName = 'auth_settings';
const String activeProfileKey = 'active_user_id';

/// Wraps Hive access for cached profiles. This is the *only* class in the
/// app that talks to Hive for Auth data - the Repository never touches
/// Hive directly.
class AuthLocalDataSource {
  const AuthLocalDataSource();

  Future<Box<UserProfileHiveModel>> _profilesBox() =>
      Hive.openBox<UserProfileHiveModel>(profilesBoxName);

  Future<Box<dynamic>> _settingsBox() =>
      Hive.openBox<dynamic>(activeProfileSettingsBoxName);

  Future<void> cacheProfile(UserProfileHiveModel model) async {
    final Box<UserProfileHiveModel> box = await _profilesBox();
    await box.put(model.userId, model);
  }

  Future<void> setActiveProfile(String userId) async {
    final Box<dynamic> box = await _settingsBox();
    await box.put(activeProfileKey, userId);
  }

  /// Returns the model for whichever userId was last marked active, or
  /// null if none has ever been cached/activated on this device.
  Future<UserProfileHiveModel?> getActiveProfile() async {
    final Box<dynamic> settings = await _settingsBox();
    final String? activeUserId = settings.get(activeProfileKey) as String?;
    if (activeUserId == null) return null;

    final Box<UserProfileHiveModel> profiles = await _profilesBox();
    return profiles.get(activeUserId);
  }

  Future<List<UserProfileHiveModel>> getAllProfiles() async {
    final Box<UserProfileHiveModel> box = await _profilesBox();
    return box.values.toList();
  }

  /// Clears the "active" pointer only - other cached profiles on a
  /// shared device remain untouched so they don't need to sign in again.
  Future<void> clearActiveProfile() async {
    final Box<dynamic> box = await _settingsBox();
    await box.delete(activeProfileKey);
  }
}
