import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/entities/playlist.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class GetPlaylistsUseCase implements UseCase<List<Playlist>, NoParams> {
  const GetPlaylistsUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<List<Playlist>>> call(NoParams params) =>
      _repository.getPlaylists();
}
