import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/player_repository.dart';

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
