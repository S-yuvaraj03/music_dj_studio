import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class PauseUseCase implements UseCase<void, NoParams> {
  const PauseUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.pause();
}
