import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/dj_engine_repository.dart';

class ReleaseDjEngineUseCase implements UseCase<void, NoParams> {
  const ReleaseDjEngineUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.stopAll();
}
