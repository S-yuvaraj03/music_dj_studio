import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_browse_repository.dart';

class GetRecentSearchesUseCase implements UseCase<List<String>, NoParams> {
  const GetRecentSearchesUseCase(this._repository);

  final LibraryBrowseRepository _repository;

  @override
  Future<Result<List<String>>> call(NoParams params) =>
      _repository.getRecentSearches();
}
