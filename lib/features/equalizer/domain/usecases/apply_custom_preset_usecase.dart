import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class ApplyCustomPresetParams {
  const ApplyCustomPresetParams(this.presetId);
  final String presetId;
}

class ApplyCustomPresetUseCase implements UseCase<void, ApplyCustomPresetParams> {
  const ApplyCustomPresetUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(ApplyCustomPresetParams params) =>
      _repository.applyCustomPreset(params.presetId);
}
