import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

/// Contract for track-level engagement data: favorites, recently played,
/// most played. Kept separate from `LibraryRepository` (scanning) and
/// `LibraryBrowseRepository` (grouping/search) since this is genuinely
/// distinct responsibility - user engagement history, not library
/// content itself.
abstract interface class LibraryEngagementRepository {
  Future<Result<bool>> isTrackFavorite(String trackId);
  Future<Result<void>> toggleFavoriteTrack(String trackId);
  Future<Result<List<Track>>> getFavoriteTracks();

  /// Called whenever a track starts playing - increments its play count
  /// and updates its last-played timestamp. The Player feature (Day 7)
  /// will call this; today it's called from a temporary tap-to-simulate
  /// handler in the Library screen so Recently Played / Most Played can
  /// be tested before real playback exists.
  Future<Result<void>> recordTrackPlayed(String trackId);

  Future<Result<List<Track>>> getRecentlyPlayed({int limit = 20});
  Future<Result<List<Track>>> getMostPlayed({int limit = 20});
}
