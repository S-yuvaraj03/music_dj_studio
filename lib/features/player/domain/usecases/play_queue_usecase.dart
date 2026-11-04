import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../repositories/player_repository.dart';

class PlayQueueParams {
  const PlayQueueParams({required this.tracks, required this.startIndex});

  final List<Track> tracks;
  final int startIndex;
}

class PlayQueueUseCase implements UseCase<void, PlayQueueParams> {
  const PlayQueueUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(PlayQueueParams params) =>
      _repository.playQueue(params.tracks, params.startIndex);
}
