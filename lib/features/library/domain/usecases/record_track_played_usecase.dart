import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_engagement_repository.dart';

class RecordTrackPlayedParams {
  const RecordTrackPlayedParams(this.trackId);

  final String trackId;
}

class RecordTrackPlayedUseCase
    implements UseCase<void, RecordTrackPlayedParams> {
  const RecordTrackPlayedUseCase(this._repository);

  final LibraryEngagementRepository _repository;

  @override
  Future<Result<void>> call(RecordTrackPlayedParams params) =>
      _repository.recordTrackPlayed(params.trackId);
}
