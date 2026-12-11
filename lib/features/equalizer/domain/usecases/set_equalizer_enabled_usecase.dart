import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/equalizer_repository.dart';

class SetEqualizerEnabledParams {
  const SetEqualizerEnabledParams({required this.enabled});
  final bool enabled;
}

class SetEqualizerEnabledUseCase
    implements UseCase<void, SetEqualizerEnabledParams> {
  const SetEqualizerEnabledUseCase(this._repository);

  final EqualizerRepository _repository;

  @override
  Future<Result<void>> call(SetEqualizerEnabledParams params) =>
      _repository.setEnabled(enabled: params.enabled);
}
