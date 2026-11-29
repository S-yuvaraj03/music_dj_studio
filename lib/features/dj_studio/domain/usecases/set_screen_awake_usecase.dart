import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/dj_engine_repository.dart';

class SetScreenAwakeParams {
  const SetScreenAwakeParams({required this.awake});

  final bool awake;
}

class SetScreenAwakeUseCase implements UseCase<void, SetScreenAwakeParams> {
  const SetScreenAwakeUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetScreenAwakeParams params) =>
      _repository.setScreenAwake(params.awake);
}
