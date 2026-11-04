import '../../../../core/user/current_user_provider.dart';
import 'auth_local_datasource.dart';
import '../models/user_profile_hive_model.dart';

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
