import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class SeekParams {
  const SeekParams(this.positionMs);

  final int positionMs;
}

class SeekUseCase implements UseCase<void, SeekParams> {
  const SeekUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(SeekParams params) =>
      _repository.seekTo(params.positionMs);
}
