import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/album.dart';
import '../repositories/library_browse_repository.dart';

class GetAlbumsUseCase implements UseCase<List<Album>, NoParams> {
  const GetAlbumsUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<Album>>> call(NoParams params) =>
      _repository.getAlbums();
}
