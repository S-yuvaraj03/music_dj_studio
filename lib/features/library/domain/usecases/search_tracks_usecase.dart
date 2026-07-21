import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class SearchTracksParams {
  const SearchTracksParams(this.query);

  final String query;
}

class SearchTracksUseCase implements UseCase<List<Track>, SearchTracksParams> {
  const SearchTracksUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<Track>>> call(SearchTracksParams params) =>
      _repository.searchTracks(params.query);
}
