import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/mix_creator_repository.dart';

class CancelMixUseCase implements UseCase<void, NoParams> {
  const CancelMixUseCase(this._repository);

  final MixCreatorRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.cancel();
}
