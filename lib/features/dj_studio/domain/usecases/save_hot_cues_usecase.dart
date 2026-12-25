import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/hot_cues.dart';
import '../repositories/hot_cue_repository.dart';

class SaveHotCuesParams {
  const SaveHotCuesParams({required this.trackId, required this.cues});

  final String trackId;
  final HotCues cues;
}

class SaveHotCuesUseCase implements UseCase<void, SaveHotCuesParams> {
  const SaveHotCuesUseCase(this._repository);

  final HotCueRepository _repository;

  @override
  Future<Result<void>> call(SaveHotCuesParams params) =>
      _repository.save(params.trackId, params.cues);
}
