import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/user_profile.dart';
import '../repositories/auth_repository.dart';

class SwitchProfileParams {
  const SwitchProfileParams(this.userId);

  final String userId;
}

class SwitchProfileUseCase
    implements UseCase<UserProfile, SwitchProfileParams> {
  const SwitchProfileUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<UserProfile>> call(SwitchProfileParams params) =>
      _repository.switchToProfile(params.userId);
}
