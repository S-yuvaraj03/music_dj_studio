import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/main_player_gateway.dart';

class PauseMainPlayerUseCase implements UseCase<void, NoParams> {
  const PauseMainPlayerUseCase(this._gateway);

  final MainPlayerGateway _gateway;

  @override
  Future<Result<void>> call(NoParams params) => _gateway.pause();
}
