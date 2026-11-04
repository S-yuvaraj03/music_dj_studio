import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/bookmark.dart';
import '../repositories/player_repository.dart';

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
