import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/artist.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class GetArtistsUseCase implements UseCase<List<Artist>, NoParams> {
  const GetArtistsUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<Artist>>> call(NoParams params) =>
      _repository.getArtists();
}
