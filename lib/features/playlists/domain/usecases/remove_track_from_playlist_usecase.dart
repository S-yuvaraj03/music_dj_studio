import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/playlist_repository.dart';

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
