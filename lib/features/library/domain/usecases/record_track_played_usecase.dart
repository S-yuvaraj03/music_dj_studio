import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_engagement_repository.dart';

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
