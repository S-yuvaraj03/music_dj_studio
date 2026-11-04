import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_browse_repository.dart';

class GetUseGridViewUseCase implements UseCase<bool, NoParams> {
  const GetUseGridViewUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<bool>> call(NoParams params) => _repository.getUseGridView();
}
