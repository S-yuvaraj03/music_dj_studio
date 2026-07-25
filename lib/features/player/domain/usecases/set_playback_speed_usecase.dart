import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class SetPlaybackSpeedParams {
  const SetPlaybackSpeedParams(this.speed);

  final double speed;
}

class SetPlaybackSpeedUseCase implements UseCase<void, SetPlaybackSpeedParams> {
  const SetPlaybackSpeedUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(SetPlaybackSpeedParams params) =>
      _repository.setPlaybackSpeed(params.speed);
}
