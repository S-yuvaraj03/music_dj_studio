import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_repository.dart';

class ScanLibraryParams {
  const ScanLibraryParams({this.incremental = true});

  final bool incremental;
}

/// Returns the number of tracks added/updated by the scan.
class ScanLibraryUseCase implements UseCase<int, ScanLibraryParams> {
  const ScanLibraryUseCase(this._repository);

  final LibraryRepository _repository;

  @override
  Future<Result<int>> call(ScanLibraryParams params) =>
      _repository.scanLibrary(incremental: params.incremental);
}
