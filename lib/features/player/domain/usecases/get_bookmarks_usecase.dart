import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/entities/bookmark.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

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
