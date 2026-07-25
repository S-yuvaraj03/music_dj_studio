import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class DeletePlaylistParams {
  const DeletePlaylistParams(this.playlistId);

  final String playlistId;
}

class DeletePlaylistUseCase implements UseCase<void, DeletePlaylistParams> {
  const DeletePlaylistUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(DeletePlaylistParams params) =>
      _repository.deletePlaylist(params.playlistId);
}
