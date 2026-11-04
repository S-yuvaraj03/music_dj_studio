import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../repositories/player_repository.dart';

class AddToQueueParams {
  const AddToQueueParams(this.track);

  final Track track;
}

class AddToQueueUseCase implements UseCase<void, AddToQueueParams> {
  const AddToQueueUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(AddToQueueParams params) =>
      _repository.addToQueue(params.track);
}
