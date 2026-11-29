import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class SetDeckRateParams {
  const SetDeckRateParams({required this.deck, required this.rate});

  final DeckId deck;
  final double rate;
}

class SetDeckRateUseCase implements UseCase<void, SetDeckRateParams> {
  const SetDeckRateUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetDeckRateParams params) =>
      _repository.setRate(params.deck, params.rate);
}
