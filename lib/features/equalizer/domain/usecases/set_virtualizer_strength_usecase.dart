import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class SetVirtualizerStrengthParams {
  const SetVirtualizerStrengthParams(this.strength0To1000);
  final int strength0To1000;
}

class SetVirtualizerStrengthUseCase implements UseCase<void, SetVirtualizerStrengthParams> {
  const SetVirtualizerStrengthUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(SetVirtualizerStrengthParams params) =>
      _repository.setVirtualizerStrength(params.strength0To1000);
}
