import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class GetUseGridViewUseCase implements UseCase<bool, NoParams> {
  const GetUseGridViewUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<bool>> call(NoParams params) => _repository.getUseGridView();
}
