import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class DeleteCustomPresetParams {
  const DeleteCustomPresetParams(this.presetId);
  final String presetId;
}

class DeleteCustomPresetUseCase implements UseCase<void, DeleteCustomPresetParams> {
  const DeleteCustomPresetUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(DeleteCustomPresetParams params) =>
      _repository.deleteCustomPreset(params.presetId);
}
