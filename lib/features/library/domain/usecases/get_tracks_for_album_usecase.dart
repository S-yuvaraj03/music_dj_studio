import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/track.dart';
import '../repositories/library_browse_repository.dart';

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
