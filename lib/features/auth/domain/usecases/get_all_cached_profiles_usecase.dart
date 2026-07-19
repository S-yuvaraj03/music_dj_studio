import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';
import 'package:music_dj_studio/features/auth/domain/repositories/auth_repository.dart';

class GetAllCachedProfilesUseCase
    implements UseCase<List<UserProfile>, NoParams> {
  const GetAllCachedProfilesUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<List<UserProfile>>> call(NoParams params) =>
      _repository.getAllCachedProfiles();
}
