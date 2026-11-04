import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/playlist_repository.dart';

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
