import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/player_repository.dart';

class ResumeUseCase implements UseCase<void, NoParams> {
  const ResumeUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.resume();
}
