import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class SetDeckFilterParams {
  const SetDeckFilterParams({required this.deck, required this.value});

  final DeckId deck;

  /// -1 = low-pass (muffled), 0 = off, +1 = high-pass (thin).
  final double value;
}

class SetDeckFilterUseCase implements UseCase<void, SetDeckFilterParams> {
  const SetDeckFilterUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetDeckFilterParams params) =>
      _repository.setFilter(params.deck, params.value);
}
