import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class SetBandLevelParams {
  const SetBandLevelParams({required this.bandIndex, required this.levelMillibels});
  final int bandIndex;
  final int levelMillibels;
}

class SetBandLevelUseCase implements UseCase<void, SetBandLevelParams> {
  const SetBandLevelUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(SetBandLevelParams params) =>
      _repository.setBandLevel(params.bandIndex, params.levelMillibels);
}
