import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../entities/eq_band.dart';
import '../repositories/dj_engine_repository.dart';

class SetEqKillParams {
  const SetEqKillParams({
    required this.deck,
    required this.band,
    required this.kill,
  });

  final DeckId deck;
  final EqBand band;
  final bool kill;
}

/// Silences (or restores) one EQ band of a deck.
class SetEqKillUseCase implements UseCase<void, SetEqKillParams> {
  const SetEqKillUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetEqKillParams params) =>
      _repository.setEqKill(params.deck, params.band, params.kill);
}
