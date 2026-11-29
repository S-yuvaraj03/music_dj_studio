import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class SetDeckGainParams {
  const SetDeckGainParams({required this.deck, required this.gain});

  final DeckId deck;
  final double gain;
}

class SetDeckGainUseCase implements UseCase<void, SetDeckGainParams> {
  const SetDeckGainUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetDeckGainParams params) =>
      _repository.setChannelGain(params.deck, params.gain);
}
