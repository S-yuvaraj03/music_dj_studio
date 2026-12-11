import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../entities/dj_limits.dart';
import '../repositories/dj_engine_repository.dart';

class BackspinDeckParams {
  const BackspinDeckParams({required this.deck});

  final DeckId deck;
}

/// Fast rewind that winds down to a stop, then plays on forwards.
class BackspinDeckUseCase implements UseCase<void, BackspinDeckParams> {
  const BackspinDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(BackspinDeckParams params) =>
      _repository.backspin(params.deck, DjLimits.backspinDuration);
}
