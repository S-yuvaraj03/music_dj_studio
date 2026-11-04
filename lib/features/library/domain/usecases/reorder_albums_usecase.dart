import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_browse_repository.dart';

class ReorderAlbumsParams {
  const ReorderAlbumsParams(this.orderedAlbumIds);

  final List<String> orderedAlbumIds;
}

class ReorderAlbumsUseCase implements UseCase<void, ReorderAlbumsParams> {
  const ReorderAlbumsUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<void>> call(ReorderAlbumsParams params) =>
      _repository.reorderAlbums(params.orderedAlbumIds);
}
