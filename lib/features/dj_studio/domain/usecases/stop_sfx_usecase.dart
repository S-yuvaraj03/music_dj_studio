import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/dj_engine_repository.dart';

/// Fades out every sound effect that is currently playing.
class StopSfxUseCase implements UseCase<void, NoParams> {
  const StopSfxUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.stopSfx();
}
