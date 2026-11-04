import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/track.dart';
import '../repositories/library_engagement_repository.dart';

class GetRecentlyPlayedUseCase implements UseCase<List<Track>, NoParams> {
  const GetRecentlyPlayedUseCase(this._repository);

  final LibraryEngagementRepository _repository;

  @override
  Future<Result<List<Track>>> call(NoParams params) =>
      _repository.getRecentlyPlayed();
}
