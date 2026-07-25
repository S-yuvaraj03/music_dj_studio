import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class RenamePlaylistParams {
  const RenamePlaylistParams({
    required this.playlistId,
    required this.newName,
  });

  final String playlistId;
  final String newName;
}

class RenamePlaylistUseCase implements UseCase<void, RenamePlaylistParams> {
  const RenamePlaylistUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(RenamePlaylistParams params) =>
      _repository.renamePlaylist(params.playlistId, params.newName);
}
