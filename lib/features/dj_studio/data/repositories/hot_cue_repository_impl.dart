import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../../core/user/current_user_provider.dart';
import '../../domain/entities/hot_cues.dart';
import '../../domain/repositories/hot_cue_repository.dart';
import '../datasources/hot_cue_local_datasource.dart';

class HotCueRepositoryImpl implements HotCueRepository {
  const HotCueRepositoryImpl(this._local, this._currentUser);

  final HotCueLocalDataSource _local;
  final CurrentUserProvider _currentUser;

  @override
  Future<Result<HotCues>> load(String trackId) async {
    try {
      final String? userId = await _currentUser.getCurrentUserId();
      // Nobody signed in: nothing saved to find.
      if (userId == null) return const Success<HotCues>(HotCues());
      return Success<HotCues>(await _local.load(userId, trackId));
    } on Exception {
      return const Error<HotCues>(CacheFailure('Could not read the saved cues.'));
    }
  }

  @override
  Future<Result<void>> save(String trackId, HotCues cues) async {
    try {
      final String? userId = await _currentUser.getCurrentUserId();
      if (userId == null) return const Success<void>(null);
      await _local.save(userId, trackId, cues);
      return const Success<void>(null);
    } on Exception {
      return const Error<void>(CacheFailure('Could not save the cues.'));
    }
  }
}
