import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/media_permission_status.dart';
import '../repositories/library_repository.dart';

class RequestMediaPermissionUseCase
    implements UseCase<MediaPermissionStatus, NoParams> {
  const RequestMediaPermissionUseCase(this._repository);

  final LibraryRepository _repository;

  @override
  Future<Result<MediaPermissionStatus>> call(NoParams params) =>
      _repository.requestMediaPermission();
}
