import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/user_profile.dart';
import '../repositories/auth_repository.dart';

class SignInWithAppleUseCase implements UseCase<UserProfile, NoParams> {
  const SignInWithAppleUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<UserProfile>> call(NoParams params) =>
      _repository.signInWithApple();
}
