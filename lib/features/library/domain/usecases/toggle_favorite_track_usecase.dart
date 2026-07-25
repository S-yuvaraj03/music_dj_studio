import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_engagement_repository.dart';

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
