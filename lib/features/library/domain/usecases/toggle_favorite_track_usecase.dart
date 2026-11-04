import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_engagement_repository.dart';

class ToggleFavoriteTrackParams {
  const ToggleFavoriteTrackParams(this.trackId);

  final String trackId;
}

class ToggleFavoriteTrackUseCase
    implements UseCase<void, ToggleFavoriteTrackParams> {
  const ToggleFavoriteTrackUseCase(this._repository);

  final LibraryEngagementRepository _repository;

  @override
  Future<Result<void>> call(ToggleFavoriteTrackParams params) =>
      _repository.toggleFavoriteTrack(params.trackId);
}
