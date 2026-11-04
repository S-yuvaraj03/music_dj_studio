import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/player_repository.dart';

class ReorderQueueItemParams {
  const ReorderQueueItemParams({required this.fromIndex, required this.toIndex});

  final int fromIndex;
  final int toIndex;
}

class ReorderQueueItemUseCase
    implements UseCase<void, ReorderQueueItemParams> {
  const ReorderQueueItemUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(ReorderQueueItemParams params) =>
      _repository.reorderQueueItem(params.fromIndex, params.toIndex);
}
