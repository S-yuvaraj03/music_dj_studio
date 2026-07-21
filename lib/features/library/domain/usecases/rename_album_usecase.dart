import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class RenameAlbumParams {
  const RenameAlbumParams({required this.albumId, required this.newName});

  final String albumId;
  final String newName;
}

class RenameAlbumUseCase implements UseCase<void, RenameAlbumParams> {
  const RenameAlbumUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<void>> call(RenameAlbumParams params) =>
      _repository.renameAlbum(params.albumId, params.newName);
}
