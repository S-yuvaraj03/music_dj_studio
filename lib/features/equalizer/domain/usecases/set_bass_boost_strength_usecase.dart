import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class SetBassBoostStrengthParams {
  const SetBassBoostStrengthParams(this.strength0To1000);
  final int strength0To1000;
}

class SetBassBoostStrengthUseCase implements UseCase<void, SetBassBoostStrengthParams> {
  const SetBassBoostStrengthUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(SetBassBoostStrengthParams params) =>
      _repository.setBassBoostStrength(params.strength0To1000);
}
