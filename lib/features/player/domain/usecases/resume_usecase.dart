import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class ResumeUseCase implements UseCase<void, NoParams> {
  const ResumeUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.resume();
}
