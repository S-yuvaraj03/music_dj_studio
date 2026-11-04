import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/folder_group.dart';
import '../repositories/library_browse_repository.dart';

/// Android-only - see [FolderGroup] doc comment.
class GetFoldersUseCase implements UseCase<List<FolderGroup>, NoParams> {
  const GetFoldersUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<FolderGroup>>> call(NoParams params) =>
      _repository.getFolders();
}
