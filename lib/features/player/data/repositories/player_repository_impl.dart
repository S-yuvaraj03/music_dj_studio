import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/data/datasources/bookmark_local_datasource.dart';
import 'package:music_dj_studio/features/player/data/datasources/native_player_datasource.dart';
import 'package:music_dj_studio/features/player/data/models/bookmark_hive_model.dart';
import 'package:music_dj_studio/features/player/domain/entities/bookmark.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_progress.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_status.dart';
import 'package:music_dj_studio/features/player/domain/entities/player_queue.dart';
import 'package:music_dj_studio/features/player/domain/entities/repeat_mode.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';
import 'package:permission_handler/permission_handler.dart';

class PlayerRepositoryImpl implements PlayerRepository {
  PlayerRepositoryImpl(
    this._native,
    this._bookmarkLocal,
    this._currentUserProvider,
  ) {
    // Native ExoPlayer/AVQueuePlayer is authoritative for "which index in
    // the queue is currently playing" (it owns shuffle/repeat semantics
    // internally) - Dart just mirrors that into `_queue` for the UI.
    _native.currentIndexStream.listen(_onNativeIndexChanged);
    _queueController = StreamController<PlayerQueue>.broadcast(
      onListen: () => _queueController.add(_queue),
    );
  }

  final NativePlayerDataSource _native;
  final BookmarkLocalDataSource _bookmarkLocal;
  final CurrentUserProvider _currentUserProvider;

  PlayerQueue _queue = const PlayerQueue();
  late final StreamController<PlayerQueue> _queueController;

  @override
  Future<Result<void>> playQueue(List<Track> tracks, int startIndex) async {
    try {
      // Android 13+ requires POST_NOTIFICATIONS to be granted at
      // RUNTIME, not just declared in the manifest - without this,
      // Media3's MediaSessionService silently fails to show its
      // foreground notification (no crash, no error, it just never
      // appears). That's exactly what caused playback to stop the
      // moment the screen locked: the service was never actually
      // promoted to a true foreground service, so Android throttled it
      // like any ordinary background service. Only relevant on
      // Android - iOS has no equivalent runtime notification gate for
      // this.
      if (Platform.isAndroid) {
        await Permission.notification.request();
      }

      final List<Map<String, String?>> items = tracks
          .map(
            (Track t) => <String, String?>{
              'trackId': t.id,
              'filePath': t.filePath,
              'title': t.title,
              'artist': t.artist,
              'album': t.album,
              'albumArtUri': t.albumArtUri,
              // See Day 4's platform note on Track.filePath - iOS items
              // are ipod-library:// asset URLs, not real file paths.
              'isRemoteAsset': Platform.isIOS ? 'true' : 'false',
            },
          )
          .toList();

      await _native.setQueue(items, startIndex);
      await _native.setShuffleModeEnabled(_queue.shuffleEnabled);
      await _native.setRepeatMode(_repeatModeToNative(_queue.repeatMode));
      await _native.play();

      _updateQueue(_queue.copyWith(tracks: tracks, currentIndex: startIndex));
      return const Success<void>(null);
    } catch (e, stackTrace) {
      // TEMP DEBUG - the previous bare `catch (_)` discarded the real
      // exception entirely, which is exactly why a failing playQueue()
      // looked like "nothing happens, no error" instead of a visible
      // failure. Run the app, tap a song, and copy anything between
      // the two "=====" lines from your console/logcat/`flutter logs`
      // and paste it back.
      debugPrint('===== PLAYQUEUE FAILED =====');
      debugPrint('Exception: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('===== END PLAYQUEUE DEBUG =====');
      return const Error<void>(NativeChannelFailure());
    }
  }

  @override
  Future<Result<void>> pause() => _guarded(_native.pause);

  @override
  Future<Result<void>> resume() => _guarded(_native.play);

  @override
  Future<Result<void>> stop() => _guarded(_native.stop);

  @override
  Future<Result<void>> skipToNext() => _guarded(_native.skipToNext);

  @override
  Future<Result<void>> skipToPrevious() => _guarded(_native.skipToPrevious);

  @override
  Future<Result<void>> reorderQueueItem(int fromIndex, int toIndex) async {
    final Result<void> result = await _guarded(
      () => _native.moveQueueItem(fromIndex, toIndex),
    );
    if (result.isSuccess) {
      final List<Track> reordered = List<Track>.of(_queue.tracks);
      final Track moved = reordered.removeAt(fromIndex);
      reordered.insert(toIndex, moved);
      // currentIndex is re-synced by native's currentIndexChanged event
      // right after this, but updating the list eagerly here avoids a
      // one-frame flash of the old order in the UI.
      _updateQueue(_queue.copyWith(tracks: reordered));
    }
    return result;
  }

  @override
  Future<Result<void>> addToQueue(Track track) async {
    final Map<String, String?> item = <String, String?>{
      'trackId': track.id,
      'filePath': track.filePath,
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'albumArtUri': track.albumArtUri,
      'isRemoteAsset': Platform.isIOS ? 'true' : 'false',
    };
    final Result<void> result = await _guarded(
      () => _native.addToQueue(item),
    );
    if (result.isSuccess) {
      _updateQueue(
        _queue.copyWith(tracks: <Track>[..._queue.tracks, track]),
      );
    }
    return result;
  }

  @override
  Future<Result<void>> seekTo(int positionMs) =>
      _guarded(() => _native.seekTo(positionMs));

  @override
  Future<Result<void>> setPlaybackSpeed(double speed) =>
      _guarded(() => _native.setPlaybackSpeed(speed));

  @override
  Future<Result<void>> setShuffleEnabled(bool enabled) async {
    final Result<void> result = await _guarded(
      () => _native.setShuffleModeEnabled(enabled),
    );
    if (result.isSuccess) {
      _updateQueue(_queue.copyWith(shuffleEnabled: enabled));
    }
    return result;
  }

  @override
  Future<Result<void>> setRepeatMode(RepeatMode mode) async {
    final Result<void> result = await _guarded(
      () => _native.setRepeatMode(_repeatModeToNative(mode)),
    );
    if (result.isSuccess) {
      _updateQueue(_queue.copyWith(repeatMode: mode));
    }
    return result;
  }

  @override
  Future<Result<void>> setSleepTimer(Duration? duration) =>
      _guarded(() => _native.setSleepTimer(duration?.inMilliseconds));

  @override
  Future<Result<Bookmark>> addBookmark(String trackId, String? label) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return const Error<Bookmark>(AuthFailure());

    final int positionMs = await _native.getCurrentPositionMs();
    final BookmarkHiveModel model = BookmarkHiveModel(
      id: '$trackId-${DateTime.now().microsecondsSinceEpoch}',
      trackId: trackId,
      positionMs: positionMs,
      label: label,
      createdAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _bookmarkLocal.save(userId, model);

    return Success(
      Bookmark(
        id: model.id,
        trackId: model.trackId,
        positionMs: model.positionMs,
        label: model.label,
        createdAtEpochMs: model.createdAtEpochMs,
      ),
    );
  }

  @override
  Future<Result<List<Bookmark>>> getBookmarks(String trackId) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return const Success<List<Bookmark>>(<Bookmark>[]);

    final List<BookmarkHiveModel> models = await _bookmarkLocal.getForTrack(
      userId,
      trackId,
    );
    return Success(
      models
          .map(
            (BookmarkHiveModel m) => Bookmark(
              id: m.id,
              trackId: m.trackId,
              positionMs: m.positionMs,
              label: m.label,
              createdAtEpochMs: m.createdAtEpochMs,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<Result<void>> deleteBookmark(String bookmarkId) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return const Error<void>(AuthFailure());
    await _bookmarkLocal.delete(userId, bookmarkId);
    return const Success<void>(null);
  }

  @override
  Stream<PlaybackStatus> get statusStream => _native.statusStream;

  @override
  Stream<PlaybackProgress> get progressStream => _native.progressStream;

  @override
  Stream<PlayerQueue> get queueStream => _queueController.stream;

  void _onNativeIndexChanged(int index) {
    _updateQueue(_queue.copyWith(currentIndex: index));
  }

  void _updateQueue(PlayerQueue updated) {
    _queue = updated;
    _queueController.add(_queue);
  }

  String _repeatModeToNative(RepeatMode mode) => switch (mode) {
        RepeatMode.off => 'off',
        RepeatMode.repeatOne => 'one',
        RepeatMode.repeatAll => 'all',
      };

  Future<Result<void>> _guarded(Future<void> Function() action) async {
    try {
      await action();
      return const Success<void>(null);
    } catch (_) {
      return const Error<void>(NativeChannelFailure());
    }
  }
}
