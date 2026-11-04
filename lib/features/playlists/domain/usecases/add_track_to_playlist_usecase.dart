import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/playlist_repository.dart';

class AddTrackToPlaylistParams {
  const AddTrackToPlaylistParams({
    required this.playlistId,
    required this.trackId,
  });

  final String playlistId;
  final String trackId;
}

class AddTrackToPlaylistUseCase
    implements UseCase<void, AddTrackToPlaylistParams> {
  const AddTrackToPlaylistUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(AddTrackToPlaylistParams params) =>
      _repository.addTrackToPlaylist(params.playlistId, params.trackId);
}
