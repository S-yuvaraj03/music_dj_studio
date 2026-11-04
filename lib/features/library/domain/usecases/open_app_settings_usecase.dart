import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/library_repository.dart';

class OpenAppSettingsUseCase implements UseCase<void, NoParams> {
  const OpenAppSettingsUseCase(this._repository);

  final LibraryRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) =>
      _repository.openAppSettings();
}
