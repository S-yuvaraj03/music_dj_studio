import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:music_dj_studio/features/auth/data/models/user_profile_hive_model.dart';

class AuthCurrentUserProviderImpl implements CurrentUserProvider {
  const AuthCurrentUserProviderImpl(this._localDataSource);

  final AuthLocalDataSource _localDataSource;

  @override
  Future<String?> getCurrentUserId() async {
    final UserProfileHiveModel? active =
        await _localDataSource.getActiveProfile();
    return active?.userId;
  }
}
