import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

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
