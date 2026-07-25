import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_engagement_repository.dart';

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
