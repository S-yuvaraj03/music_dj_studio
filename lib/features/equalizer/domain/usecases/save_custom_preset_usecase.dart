import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class SaveCustomPresetParams {
  const SaveCustomPresetParams(this.name);
  final String name;
}

class SaveCustomPresetUseCase implements UseCase<void, SaveCustomPresetParams> {
  const SaveCustomPresetUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(SaveCustomPresetParams params) =>
      _repository.saveCustomPreset(params.name);
}
