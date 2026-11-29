import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class PlayDeckParams {
  const PlayDeckParams({required this.deck});

  final DeckId deck;
}

class PlayDeckUseCase implements UseCase<void, PlayDeckParams> {
  const PlayDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(PlayDeckParams params) =>
      _repository.play(params.deck);
}
