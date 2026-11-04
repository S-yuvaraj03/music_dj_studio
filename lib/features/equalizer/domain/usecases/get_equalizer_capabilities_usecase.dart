import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/equalizer_capabilities.dart';
import '../repositories/equalizer_repository.dart';

class GetEqualizerCapabilitiesUseCase
    implements UseCase<EqualizerCapabilities, NoParams> {
  const GetEqualizerCapabilitiesUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<EqualizerCapabilities>> call(NoParams params) =>
      _repository.getCapabilities();
}
