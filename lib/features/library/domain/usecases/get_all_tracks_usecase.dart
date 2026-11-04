import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/track.dart';
import '../repositories/library_repository.dart';

class GetAllTracksUseCase implements UseCase<List<Track>, NoParams> {
  const GetAllTracksUseCase(this._repository);

  final LibraryRepository _repository;

  @override
  Future<Result<List<Track>>> call(NoParams params) =>
      _repository.getAllTracks();
}
