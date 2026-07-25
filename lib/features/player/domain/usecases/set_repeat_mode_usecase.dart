import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/entities/repeat_mode.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class SetRepeatModeParams {
  const SetRepeatModeParams(this.mode);

  final RepeatMode mode;
}

class SetRepeatModeUseCase implements UseCase<void, SetRepeatModeParams> {
  const SetRepeatModeUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(SetRepeatModeParams params) =>
      _repository.setRepeatMode(params.mode);
}
