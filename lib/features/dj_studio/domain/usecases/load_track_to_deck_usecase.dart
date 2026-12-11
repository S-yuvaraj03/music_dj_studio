import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../entities/deck_id.dart';
import '../entities/track_analysis.dart';
import '../repositories/dj_engine_repository.dart';

class LoadTrackToDeckParams {
  const LoadTrackToDeckParams({required this.deck, required this.track});

  final DeckId deck;
  final Track track;
}

/// Loads a track onto a deck and returns what the engine learned about it
/// (its tempo).
class LoadTrackToDeckUseCase
    implements UseCase<TrackAnalysis, LoadTrackToDeckParams> {
  const LoadTrackToDeckUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<TrackAnalysis>> call(LoadTrackToDeckParams params) =>
      _repository.loadTrack(params.deck, params.track);
}
