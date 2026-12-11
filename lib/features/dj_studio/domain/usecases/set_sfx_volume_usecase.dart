import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/dj_engine_repository.dart';

class SetSfxVolumeParams {
  const SetSfxVolumeParams({required this.volume});

  /// 0.0 to 1.0.
  final double volume;
}

class SetSfxVolumeUseCase implements UseCase<void, SetSfxVolumeParams> {
  const SetSfxVolumeUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetSfxVolumeParams params) =>
      _repository.setSfxVolume(params.volume);
}
