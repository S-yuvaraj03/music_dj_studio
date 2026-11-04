import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/player_repository.dart';

class DeleteBookmarkParams {
  const DeleteBookmarkParams(this.bookmarkId);

  final String bookmarkId;
}

class DeleteBookmarkUseCase implements UseCase<void, DeleteBookmarkParams> {
  const DeleteBookmarkUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(DeleteBookmarkParams params) =>
      _repository.deleteBookmark(params.bookmarkId);
}
