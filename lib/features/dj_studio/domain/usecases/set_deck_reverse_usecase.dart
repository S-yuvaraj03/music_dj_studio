import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/deck_id.dart';
import '../repositories/dj_engine_repository.dart';

class SetDeckReverseParams {
  const SetDeckReverseParams({required this.deck, required this.reversed});

  final DeckId deck;
  final bool reversed;
}

class SetDeckReverseUseCase implements UseCase<void, SetDeckReverseParams> {
  const SetDeckReverseUseCase(this._repository);

  final DjEngineRepository _repository;

  @override
  Future<Result<void>> call(SetDeckReverseParams params) =>
      _repository.setReverse(params.deck, params.reversed);
}
