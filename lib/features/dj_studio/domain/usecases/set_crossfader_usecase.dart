import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/crossfader_curve.dart';
import '../repositories/dj_engine_repository.dart';

class SetCrossfaderParams {
  const SetCrossfaderParams({required this.position, required this.curve});

  final double position;
  final CrossfaderCurve curve;
}

class SetCrossfaderUseCase implements UseCase<void, SetCrossfaderParams> {
  const SetCrossfaderUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetCrossfaderParams params) =>
      _repository.setCrossfader(params.position, params.curve);
}
