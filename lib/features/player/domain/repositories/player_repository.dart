import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/domain/entities/bookmark.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_progress.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_status.dart';
import 'package:music_dj_studio/features/player/domain/entities/player_queue.dart';
import 'package:music_dj_studio/features/player/domain/entities/repeat_mode.dart';

/// Contract for all playback control and state observation. The
/// implementation wraps the native Method/Event Channel engine - no
/// third-party audio package, per the project's locked constraint.
abstract interface class PlayerRepository {
  /// Replaces the current queue and starts playing at [startIndex].
  Future<Result<void>> playQueue(List<Track> tracks, int startIndex);

  Future<Result<void>> pause();
  Future<Result<void>> resume();
  Future<Result<void>> stop();
  Future<Result<void>> seekTo(int positionMs);
  Future<Result<void>> skipToNext();
  Future<Result<void>> skipToPrevious();

  /// Moves the track at [fromIndex] to [toIndex] within the live queue -
  /// backs the Queue screen's drag-to-reorder.
  Future<Result<void>> reorderQueueItem(int fromIndex, int toIndex);

  /// Appends [track] to the end of the live queue without interrupting
  /// current playback - backs "add to queue" from Search.
  Future<Result<void>> addToQueue(Track track);

  Future<Result<void>> setShuffleEnabled(bool enabled);
  Future<Result<void>> setRepeatMode(RepeatMode mode);
  Future<Result<void>> setPlaybackSpeed(double speed);

  /// null cancels any active sleep timer.
  Future<Result<void>> setSleepTimer(Duration? duration);

  Future<Result<Bookmark>> addBookmark(String trackId, String? label);
  Future<Result<List<Bookmark>>> getBookmarks(String trackId);
  Future<Result<void>> deleteBookmark(String bookmarkId);

  /// Live playback state, pushed from native via EventChannel.
  Stream<PlaybackStatus> get statusStream;

  /// Live position/duration, pushed from native at a throttled interval.
  Stream<PlaybackProgress> get progressStream;

  /// Live queue state - current track/index, shuffle, repeat. Updated
  /// by the repository itself (not native) since queue *order* is
  /// Dart-side business logic; native only ever plays "the current
  /// item," oblivious to shuffle/repeat semantics.
  Stream<PlayerQueue> get queueStream;
}
