import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/library/data/models/favorite_track_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/playback_stats_hive_model.dart';

String _favoritesBoxName(String userId) => 'favorite_tracks_$userId';
String _statsBoxName(String userId) => 'playback_stats_$userId';

class LibraryEngagementLocalDataSource {
  const LibraryEngagementLocalDataSource();

  Future<Box<FavoriteTrackHiveModel>> _favoritesBox(String userId) =>
      Hive.openBox<FavoriteTrackHiveModel>(_favoritesBoxName(userId));

  Future<Box<PlaybackStatsHiveModel>> _statsBox(String userId) =>
      Hive.openBox<PlaybackStatsHiveModel>(_statsBoxName(userId));

  Future<bool> isFavorite(String userId, String trackId) async {
    final Box<FavoriteTrackHiveModel> box = await _favoritesBox(userId);
    return box.containsKey(trackId);
  }

  Future<void> toggleFavorite(String userId, String trackId) async {
    final Box<FavoriteTrackHiveModel> box = await _favoritesBox(userId);
    if (box.containsKey(trackId)) {
      await box.delete(trackId);
      return;
    }
    await box.put(
      trackId,
      FavoriteTrackHiveModel(
        trackId: trackId,
        favoritedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<Set<String>> getFavoriteTrackIds(String userId) async {
    final Box<FavoriteTrackHiveModel> box = await _favoritesBox(userId);
    return box.keys.cast<String>().toSet();
  }

  Future<void> recordPlay(String userId, String trackId) async {
    final Box<PlaybackStatsHiveModel> box = await _statsBox(userId);
    final PlaybackStatsHiveModel? existing = box.get(trackId);
    final PlaybackStatsHiveModel updated = existing?.incremented() ??
        PlaybackStatsHiveModel(
          trackId: trackId,
          playCount: 1,
          lastPlayedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
        );
    await box.put(trackId, updated);
  }

  Future<List<PlaybackStatsHiveModel>> getStatsSortedByLastPlayed(
    String userId, {
    required int limit,
  }) async {
    final Box<PlaybackStatsHiveModel> box = await _statsBox(userId);
    final List<PlaybackStatsHiveModel> stats = box.values.toList()
      ..sort(
        (PlaybackStatsHiveModel a, PlaybackStatsHiveModel b) =>
            b.lastPlayedAtEpochMs.compareTo(a.lastPlayedAtEpochMs),
      );
    return stats.take(limit).toList();
  }

  Future<List<PlaybackStatsHiveModel>> getStatsSortedByPlayCount(
    String userId, {
    required int limit,
  }) async {
    final Box<PlaybackStatsHiveModel> box = await _statsBox(userId);
    final List<PlaybackStatsHiveModel> stats = box.values.toList()
      ..sort(
        (PlaybackStatsHiveModel a, PlaybackStatsHiveModel b) =>
            b.playCount.compareTo(a.playCount),
      );
    return stats.take(limit).toList();
  }
}
