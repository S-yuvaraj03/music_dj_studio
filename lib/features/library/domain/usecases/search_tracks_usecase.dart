import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/track.dart';
import '../repositories/library_browse_repository.dart';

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
