import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/user_profile.dart';
import '../repositories/auth_repository.dart';

/// Reads the last-active cached profile with zero network calls - this is
/// what Splash calls on every app launch to decide Home vs. Login,
/// fulfilling the "online-first-login, offline-after" model.
class GetCachedProfileUseCase implements UseCase<UserProfile, NoParams> {
  const GetCachedProfileUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<UserProfile>> call(NoParams params) =>
      _repository.getCachedProfile();
}
