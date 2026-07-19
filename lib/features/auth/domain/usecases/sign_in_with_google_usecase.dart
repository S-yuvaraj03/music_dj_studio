import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';
import 'package:music_dj_studio/features/auth/domain/repositories/auth_repository.dart';

class SignInWithGoogleUseCase implements UseCase<UserProfile, NoParams> {
  const SignInWithGoogleUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<UserProfile>> call(NoParams params) =>
      _repository.signInWithGoogle();
}
