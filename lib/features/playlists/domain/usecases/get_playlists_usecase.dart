import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/playlist.dart';
import '../repositories/playlist_repository.dart';

class GetPlaylistsUseCase implements UseCase<List<Playlist>, NoParams> {
  const GetPlaylistsUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<List<Playlist>>> call(NoParams params) =>
      _repository.getPlaylists();
}
