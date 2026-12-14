import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../entities/eq_band.dart';
import '../repositories/dj_engine_repository.dart';

class SetEqGainParams {
  const SetEqGainParams({
    required this.deck,
    required this.band,
    required this.gainDb,
  });

  final DeckId deck;
  final EqBand band;
  final double gainDb;
}

class SetEqGainUseCase implements UseCase<void, SetEqGainParams> {
  const SetEqGainUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetEqGainParams params) =>
      _repository.setEqGain(params.deck, params.band, params.gainDb);
}
