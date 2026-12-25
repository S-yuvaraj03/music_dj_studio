import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class UnloadDeckParams {
  const UnloadDeckParams({required this.deck});

  final DeckId deck;
}

/// Eject: takes the song off a deck.
class UnloadDeckUseCase implements UseCase<void, UnloadDeckParams> {
  const UnloadDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(UnloadDeckParams params) =>
      _repository.unloadTrack(params.deck);
}
