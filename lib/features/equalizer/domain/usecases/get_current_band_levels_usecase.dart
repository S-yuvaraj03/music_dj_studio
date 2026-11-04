import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class GetCurrentBandLevelsUseCase implements UseCase<List<int>, NoParams> {
  const GetCurrentBandLevelsUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<List<int>>> call(NoParams params) =>
      _repository.getCurrentBandLevels();
}
