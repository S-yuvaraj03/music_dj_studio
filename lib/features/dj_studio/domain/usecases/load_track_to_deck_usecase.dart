import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class LoadTrackToDeckParams {
  const LoadTrackToDeckParams({required this.deck, required this.track});

  final DeckId deck;
  final Track track;
}

class LoadTrackToDeckUseCase
    implements UseCase<void, LoadTrackToDeckParams> {
  const LoadTrackToDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(LoadTrackToDeckParams params) =>
      _repository.loadTrack(params.deck, params.track);
}
