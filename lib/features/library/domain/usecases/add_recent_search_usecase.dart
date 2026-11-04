import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_browse_repository.dart';

class AddRecentSearchParams {
  const AddRecentSearchParams(this.query);

  final String query;
}

class AddRecentSearchUseCase implements UseCase<void, AddRecentSearchParams> {
  const AddRecentSearchUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<void>> call(AddRecentSearchParams params) =>
      _repository.addRecentSearch(params.query);
}
