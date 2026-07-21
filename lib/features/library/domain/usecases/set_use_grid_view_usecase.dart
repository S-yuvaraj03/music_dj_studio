import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class SetUseGridViewParams {
  const SetUseGridViewParams(this.useGrid);

  final bool useGrid;
}

class SetUseGridViewUseCase implements UseCase<void, SetUseGridViewParams> {
  const SetUseGridViewUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<void>> call(SetUseGridViewParams params) =>
      _repository.setUseGridView(params.useGrid);
}
