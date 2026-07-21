import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class GetAlbumsUseCase implements UseCase<List<Album>, NoParams> {
  const GetAlbumsUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<Album>>> call(NoParams params) =>
      _repository.getAlbums();
}
