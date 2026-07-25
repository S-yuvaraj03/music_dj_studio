import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/player/domain/entities/bookmark.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class AddBookmarkParams {
  const AddBookmarkParams({required this.trackId, this.label});

  final String trackId;
  final String? label;
}

class AddBookmarkUseCase implements UseCase<Bookmark, AddBookmarkParams> {
  const AddBookmarkUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<Bookmark>> call(AddBookmarkParams params) =>
      _repository.addBookmark(params.trackId, params.label);
}
