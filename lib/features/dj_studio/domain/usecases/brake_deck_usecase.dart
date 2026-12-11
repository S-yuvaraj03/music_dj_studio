import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../entities/dj_limits.dart';
import '../repositories/dj_engine_repository.dart';

class BrakeDeckParams {
  const BrakeDeckParams({required this.deck});

  final DeckId deck;
}

/// Turntable-style stop: speed and pitch fall to zero, then the deck pauses.
class BrakeDeckUseCase implements UseCase<void, BrakeDeckParams> {
  const BrakeDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(BrakeDeckParams params) =>
      _repository.brake(params.deck, DjLimits.brakeDuration);
}
