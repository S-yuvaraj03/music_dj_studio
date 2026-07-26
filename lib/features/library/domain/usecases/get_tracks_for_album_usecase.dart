import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class GetTracksForAlbumParams {
  const GetTracksForAlbumParams(this.albumId);

  final String albumId;
}

class GetTracksForAlbumUseCase
    implements UseCase<List<Track>, GetTracksForAlbumParams> {
  const GetTracksForAlbumUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<Track>>> call(GetTracksForAlbumParams params) =>
      _repository.getTracksForAlbum(params.albumId);
}
