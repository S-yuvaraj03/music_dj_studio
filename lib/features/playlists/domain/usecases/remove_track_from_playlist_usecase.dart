import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class RemoveTrackFromPlaylistParams {
  const RemoveTrackFromPlaylistParams({
    required this.playlistId,
    required this.trackId,
  });

  final String playlistId;
  final String trackId;
}

class RemoveTrackFromPlaylistUseCase
    implements UseCase<void, RemoveTrackFromPlaylistParams> {
  const RemoveTrackFromPlaylistUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(RemoveTrackFromPlaylistParams params) =>
      _repository.removeTrackFromPlaylist(params.playlistId, params.trackId);
}
