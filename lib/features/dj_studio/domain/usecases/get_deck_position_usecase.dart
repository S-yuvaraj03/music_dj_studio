import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class GetDeckPositionParams {
  const GetDeckPositionParams({required this.deck});

  final DeckId deck;
}

/// The exact playhead position right now. Used to place cues and loops: the
/// position on screen comes from a stream that is up to 100 ms old, which
/// would put every cue early.
class GetDeckPositionUseCase
    implements UseCase<Duration, GetDeckPositionParams> {
  const GetDeckPositionUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<Duration>> call(GetDeckPositionParams params) =>
      _repository.getPosition(params.deck);
}
