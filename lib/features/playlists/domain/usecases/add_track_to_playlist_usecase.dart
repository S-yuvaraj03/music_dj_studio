import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class AddTrackToPlaylistParams {
  const AddTrackToPlaylistParams({
    required this.playlistId,
    required this.trackId,
  });

  final String playlistId;
  final String trackId;
}

class AddTrackToPlaylistUseCase
    implements UseCase<void, AddTrackToPlaylistParams> {
  const AddTrackToPlaylistUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(AddTrackToPlaylistParams params) =>
      _repository.addTrackToPlaylist(params.playlistId, params.trackId);
}
