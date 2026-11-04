import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/artist.dart';
import '../repositories/library_browse_repository.dart';

class GetArtistsUseCase implements UseCase<List<Artist>, NoParams> {
  const GetArtistsUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<Artist>>> call(NoParams params) =>
      _repository.getArtists();
}
