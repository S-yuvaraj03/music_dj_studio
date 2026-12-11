import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/player_repository.dart';

class SetShuffleEnabledParams {
  const SetShuffleEnabledParams({required this.enabled});

  final bool enabled;
}

class SetShuffleEnabledUseCase
    implements UseCase<void, SetShuffleEnabledParams> {
  const SetShuffleEnabledUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(SetShuffleEnabledParams params) =>
      _repository.setShuffleEnabled(enabled: params.enabled);
}
