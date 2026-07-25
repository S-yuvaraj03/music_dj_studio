import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class SetSleepTimerParams {
  const SetSleepTimerParams(this.duration);

  /// null cancels any active timer.
  final Duration? duration;
}

class SetSleepTimerUseCase implements UseCase<void, SetSleepTimerParams> {
  const SetSleepTimerUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(SetSleepTimerParams params) =>
      _repository.setSleepTimer(params.duration);
}
