import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/playlist_repository.dart';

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
