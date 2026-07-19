import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';
import 'package:music_dj_studio/features/auth/domain/repositories/auth_repository.dart';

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
