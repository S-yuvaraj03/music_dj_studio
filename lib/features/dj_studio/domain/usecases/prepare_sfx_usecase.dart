import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/dj_engine_repository.dart';

/// Opens the audio output and synthesizes the pad sounds, so the first pad
/// tap has no start-up delay. Pads are silent until this has succeeded.
class PrepareSfxUseCase implements UseCase<void, NoParams> {
  const PrepareSfxUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.prepareSfx();
}
