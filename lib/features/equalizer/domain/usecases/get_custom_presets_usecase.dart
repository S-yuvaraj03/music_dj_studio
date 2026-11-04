import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/custom_equalizer_preset.dart';
import '../repositories/equalizer_repository.dart';

class GetCustomPresetsUseCase implements UseCase<List<CustomEqualizerPreset>, NoParams> {
  const GetCustomPresetsUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<List<CustomEqualizerPreset>>> call(NoParams params) =>
      _repository.getCustomPresets();
}
