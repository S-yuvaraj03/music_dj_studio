import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class SetShuffleEnabledParams {
  const SetShuffleEnabledParams(this.enabled);

  final bool enabled;
}

class SetShuffleEnabledUseCase
    implements UseCase<void, SetShuffleEnabledParams> {
  const SetShuffleEnabledUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(SetShuffleEnabledParams params) =>
      _repository.setShuffleEnabled(params.enabled);
}
