import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class ClearDeckLoopParams {
  const ClearDeckLoopParams({required this.deck});

  final DeckId deck;
}

/// Leaves the loop; playback carries on past the loop end.
class ClearDeckLoopUseCase implements UseCase<void, ClearDeckLoopParams> {
  const ClearDeckLoopUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(ClearDeckLoopParams params) =>
      _repository.clearLoop(params.deck);
}
