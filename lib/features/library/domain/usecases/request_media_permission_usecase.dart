import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/media_permission_status.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_repository.dart';

class RequestMediaPermissionUseCase
    implements UseCase<MediaPermissionStatus, NoParams> {
  const RequestMediaPermissionUseCase(this._repository);

  final LibraryRepository _repository;

  @override
  Future<Result<MediaPermissionStatus>> call(NoParams params) =>
      _repository.requestMediaPermission();
}
