import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/repeat_mode.dart';
import '../repositories/player_repository.dart';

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
