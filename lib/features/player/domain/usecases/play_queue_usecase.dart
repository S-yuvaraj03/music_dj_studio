import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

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
