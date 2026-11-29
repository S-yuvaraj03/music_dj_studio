import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class PauseDeckParams {
  const PauseDeckParams({required this.deck});

  final DeckId deck;
}

class PauseDeckUseCase implements UseCase<void, PauseDeckParams> {
  const PauseDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(PauseDeckParams params) =>
      _repository.pause(params.deck);
}
