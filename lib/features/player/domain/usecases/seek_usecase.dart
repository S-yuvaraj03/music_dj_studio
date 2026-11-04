import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/player_repository.dart';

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
