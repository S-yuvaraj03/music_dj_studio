import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_engagement_repository.dart';

class GetRecentlyPlayedUseCase implements UseCase<List<Track>, NoParams> {
  const GetRecentlyPlayedUseCase(this._repository);

  final LibraryEngagementRepository _repository;

  @override
  Future<Result<List<Track>>> call(NoParams params) =>
      _repository.getRecentlyPlayed();
}
