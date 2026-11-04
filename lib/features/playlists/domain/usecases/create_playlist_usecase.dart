import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/playlist.dart';
import '../repositories/playlist_repository.dart';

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
