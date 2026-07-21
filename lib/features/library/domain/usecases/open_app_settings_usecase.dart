import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_repository.dart';

class OpenAppSettingsUseCase implements UseCase<void, NoParams> {
  const OpenAppSettingsUseCase(this._repository);

  final LibraryRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) =>
      _repository.openAppSettings();
}
