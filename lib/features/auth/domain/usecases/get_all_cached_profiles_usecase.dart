import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/user_profile.dart';
import '../repositories/auth_repository.dart';

class GetAllCachedProfilesUseCase
    implements UseCase<List<UserProfile>, NoParams> {
  const GetAllCachedProfilesUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<List<UserProfile>>> call(NoParams params) =>
      _repository.getAllCachedProfiles();
}
