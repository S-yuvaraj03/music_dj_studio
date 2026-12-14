import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class SetDeckLoopParams {
  const SetDeckLoopParams({
    required this.deck,
    required this.start,
    required this.length,
  });

  final DeckId deck;

  /// Where the loop starts, in track time.
  final Duration start;

  /// How long the loop is, in track time.
  final Duration length;
}

class SetDeckLoopUseCase implements UseCase<void, SetDeckLoopParams> {
  const SetDeckLoopUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetDeckLoopParams params) =>
      _repository.setLoop(params.deck, params.start, params.length);
}
