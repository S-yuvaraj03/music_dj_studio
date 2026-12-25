import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_effect.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class SetDeckEffectParams {
  const SetDeckEffectParams({
    required this.deck,
    required this.settings,
    this.bpm,
  });

  final DeckId deck;
  final DeckEffectSettings settings;

  /// The deck's tempo at its current speed (null when unknown): an echo is
  /// timed to it.
  final double? bpm;
}

/// Sets a deck's echo / reverb / flanger.
class SetDeckEffectUseCase implements UseCase<void, SetDeckEffectParams> {
  const SetDeckEffectUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetDeckEffectParams params) {
    final DeckEffectSettings s = params.settings;
    return _repository.setDeckEffect(
      params.deck,
      s.type,
      s.nativeParam(bpm: params.bpm),
      s.amount,
      s.enabled,
    );
  }
}
