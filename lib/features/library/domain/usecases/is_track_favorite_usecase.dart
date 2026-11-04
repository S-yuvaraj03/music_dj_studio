import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_engagement_repository.dart';

class IsTrackFavoriteParams {
  const IsTrackFavoriteParams(this.trackId);

  final String trackId;
}

class IsTrackFavoriteUseCase implements UseCase<bool, IsTrackFavoriteParams> {
  const IsTrackFavoriteUseCase(this._repository);

  final LibraryEngagementRepository _repository;

  @override
  Future<Result<bool>> call(IsTrackFavoriteParams params) =>
      _repository.isTrackFavorite(params.trackId);
}
