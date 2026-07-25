import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/entities/playlist.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class CreatePlaylistParams {
  const CreatePlaylistParams(this.name);

  final String name;
}

class CreatePlaylistUseCase
    implements UseCase<Playlist, CreatePlaylistParams> {
  const CreatePlaylistUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<Playlist>> call(CreatePlaylistParams params) =>
      _repository.createPlaylist(params.name);
}
