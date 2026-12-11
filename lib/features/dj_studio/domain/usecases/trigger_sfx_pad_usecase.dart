import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/sfx_pad.dart';
import '../repositories/dj_engine_repository.dart';

class TriggerSfxPadParams {
  const TriggerSfxPadParams({required this.pad});

  final SfxPad pad;
}

class TriggerSfxPadUseCase implements UseCase<void, TriggerSfxPadParams> {
  const TriggerSfxPadUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(TriggerSfxPadParams params) =>
      _repository.triggerSfxPad(params.pad);
}
