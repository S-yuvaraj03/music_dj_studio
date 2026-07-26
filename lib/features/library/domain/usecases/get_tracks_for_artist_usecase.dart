import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class GetTracksForArtistParams {
  const GetTracksForArtistParams(this.artistName);

  final String artistName;
}

class GetTracksForArtistUseCase
    implements UseCase<List<Track>, GetTracksForArtistParams> {
  const GetTracksForArtistUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<Track>>> call(GetTracksForArtistParams params) =>
      _repository.getTracksForArtist(params.artistName);
}
