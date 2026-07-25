import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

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
