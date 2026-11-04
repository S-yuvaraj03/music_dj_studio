import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class ApplyNativePresetParams {
  const ApplyNativePresetParams(this.presetIndex);
  final int presetIndex;
}

class ApplyNativePresetUseCase implements UseCase<void, ApplyNativePresetParams> {
  const ApplyNativePresetUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(ApplyNativePresetParams params) =>
      _repository.applyNativePreset(params.presetIndex);
}
