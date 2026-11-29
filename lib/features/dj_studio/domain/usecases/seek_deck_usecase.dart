import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class SeekDeckParams {
  const SeekDeckParams({required this.deck, required this.position});

  final DeckId deck;
  final Duration position;
}

class SeekDeckUseCase implements UseCase<void, SeekDeckParams> {
  const SeekDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SeekDeckParams params) =>
      _repository.seek(params.deck, params.position);
}
