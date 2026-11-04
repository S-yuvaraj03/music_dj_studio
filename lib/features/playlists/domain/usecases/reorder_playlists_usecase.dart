import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/playlist_repository.dart';

class ReorderPlaylistsParams {
  const ReorderPlaylistsParams(this.orderedPlaylistIds);

  final List<String> orderedPlaylistIds;
}

class ReorderPlaylistsUseCase
    implements UseCase<void, ReorderPlaylistsParams> {
  const ReorderPlaylistsUseCase(this._repository);

  final PlaylistRepository _repository;

  @override
  Future<Result<void>> call(ReorderPlaylistsParams params) =>
      _repository.reorderPlaylists(params.orderedPlaylistIds);
}
