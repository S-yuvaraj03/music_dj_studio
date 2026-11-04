import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/playlist_repository.dart';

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
