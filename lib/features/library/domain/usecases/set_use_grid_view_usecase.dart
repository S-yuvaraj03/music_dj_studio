import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_browse_repository.dart';

class SetUseGridViewParams {
  const SetUseGridViewParams({required this.useGrid});

  final bool useGrid;
}

class SetUseGridViewUseCase implements UseCase<void, SetUseGridViewParams> {
  const SetUseGridViewUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<void>> call(SetUseGridViewParams params) =>
      _repository.setUseGridView(useGrid: params.useGrid);
}
