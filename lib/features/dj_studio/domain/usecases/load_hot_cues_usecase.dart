import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/hot_cues.dart';
import '../repositories/hot_cue_repository.dart';

class LoadHotCuesParams {
  const LoadHotCuesParams({required this.trackId});

  final String trackId;
}

class LoadHotCuesUseCase implements UseCase<HotCues, LoadHotCuesParams> {
  const LoadHotCuesUseCase(this._repository);

  final HotCueRepository _repository;

  @override
  Future<Result<HotCues>> call(LoadHotCuesParams params) =>
      _repository.load(params.trackId);
}
