import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class ReorderPlaylistTracksParams {
  const ReorderPlaylistTracksParams({
    required this.playlistId,
    required this.orderedTrackIds,
  });

  final String playlistId;
  final List<String> orderedTrackIds;
}

class ReorderPlaylistTracksUseCase
    implements UseCase<void, ReorderPlaylistTracksParams> {
  const ReorderPlaylistTracksUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(ReorderPlaylistTracksParams params) =>
      _repository.reorderPlaylistTracks(
        params.playlistId,
        params.orderedTrackIds,
      );
}
