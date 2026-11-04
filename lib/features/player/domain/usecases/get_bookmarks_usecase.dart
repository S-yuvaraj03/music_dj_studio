import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/bookmark.dart';
import '../repositories/player_repository.dart';

class GetBookmarksParams {
  const GetBookmarksParams(this.trackId);

  final String trackId;
}

class GetBookmarksUseCase
    implements UseCase<List<Bookmark>, GetBookmarksParams> {
  const GetBookmarksUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<List<Bookmark>>> call(GetBookmarksParams params) =>
      _repository.getBookmarks(params.trackId);
}
