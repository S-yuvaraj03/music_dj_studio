import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class ToggleFavoritePlaylistParams {
  const ToggleFavoritePlaylistParams(this.playlistId);

  final String playlistId;
}

class ToggleFavoritePlaylistUseCase
    implements UseCase<void, ToggleFavoritePlaylistParams> {
  const ToggleFavoritePlaylistUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(ToggleFavoritePlaylistParams params) =>
      _repository.toggleFavoritePlaylist(params.playlistId);
}
