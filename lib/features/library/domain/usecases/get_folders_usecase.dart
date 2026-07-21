import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/folder_group.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

/// Android-only - see [FolderGroup] doc comment.
class GetFoldersUseCase implements UseCase<List<FolderGroup>, NoParams> {
  const GetFoldersUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<FolderGroup>>> call(NoParams params) =>
      _repository.getFolders();
}
