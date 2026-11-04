import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class ResetEqualizerToFlatUseCase implements UseCase<void, NoParams> {
  const ResetEqualizerToFlatUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.resetToFlat();
}
