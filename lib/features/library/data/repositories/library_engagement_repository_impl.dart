import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_engagement_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/models/playback_stats_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/track_hive_model.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_engagement_repository.dart';

class LibraryEngagementRepositoryImpl implements LibraryEngagementRepository {
  const LibraryEngagementRepositoryImpl(
    this._engagementLocal,
    this._tracksSource,
    this._currentUserProvider,
  );

  final LibraryEngagementLocalDataSource _engagementLocal;
  final LibraryLocalDataSource _tracksSource;
  final CurrentUserProvider _currentUserProvider;

  Future<Result<T>> _withUserId<T>(
    Future<Result<T>> Function(String userId) action,
  ) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return Error<T>(const AuthFailure());
    return action(userId);
  }

  @override
  Future<Result<bool>> isTrackFavorite(String trackId) {
    return _withUserId(
      (String userId) async =>
          Success(await _engagementLocal.isFavorite(userId, trackId)),
    );
  }

  @override
  Future<Result<void>> toggleFavoriteTrack(String trackId) {
    return _withUserId((String userId) async {
      await _engagementLocal.toggleFavorite(userId, trackId);
      return const Success<void>(null);
    });
  }

  @override
  Future<Result<List<Track>>> getFavoriteTracks() {
    return _withUserId((String userId) async {
      final Set<String> favoriteIds =
          await _engagementLocal.getFavoriteTrackIds(userId);
      return Success(await _hydrateTracks(favoriteIds.toList()));
    });
  }

  @override
  Future<Result<void>> recordTrackPlayed(String trackId) {
    return _withUserId((String userId) async {
      await _engagementLocal.recordPlay(userId, trackId);
      return const Success<void>(null);
    });
  }

  @override
  Future<Result<List<Track>>> getRecentlyPlayed({int limit = 20}) {
    return _withUserId((String userId) async {
      final List<PlaybackStatsHiveModel> stats =
          await _engagementLocal.getStatsSortedByLastPlayed(
        userId,
        limit: limit,
      );
      return Success(
        await _hydrateTracks(
          stats.map((PlaybackStatsHiveModel s) => s.trackId).toList(),
        ),
      );
    });
  }

  @override
  Future<Result<List<Track>>> getMostPlayed({int limit = 20}) {
    return _withUserId((String userId) async {
      final List<PlaybackStatsHiveModel> stats =
          await _engagementLocal.getStatsSortedByPlayCount(
        userId,
        limit: limit,
      );
      return Success(
        await _hydrateTracks(
          stats.map((PlaybackStatsHiveModel s) => s.trackId).toList(),
        ),
      );
    });
  }

  /// Resolves a list of trackIds into full [Track] entities against Day
  /// 4's track cache, preserving [trackIds]' order (important for
  /// Recently Played / Most Played, which are pre-sorted before this
  /// call). Any trackId no longer present in the library (e.g. file
  /// deleted since last scan) is silently skipped rather than shown as
  /// a broken entry.
  Future<List<Track>> _hydrateTracks(List<String> trackIds) async {
    final List<TrackHiveModel> allTracks = await _tracksSource.getAllTracks();
    final Map<String, TrackHiveModel> byId = <String, TrackHiveModel>{
      for (final TrackHiveModel t in allTracks) t.id: t,
    };

    return trackIds
        .map((String id) => byId[id])
        .whereType<TrackHiveModel>()
        .map((TrackHiveModel t) => t.toEntity())
        .toList();
  }
}
