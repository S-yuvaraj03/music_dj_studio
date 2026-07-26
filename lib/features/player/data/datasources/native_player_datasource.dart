import 'package:flutter/services.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_progress.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_status.dart';

/// Channel names - must match exactly on the Android (Kotlin) and iOS
/// (Swift) sides.
const String playerMethodChannelName = 'com.musicdjstudio/player';
const String playerEventChannelName = 'com.musicdjstudio/player_events';

/// The only class that talks to the native playback engine. All player
/// commands (play/pause/seek/etc.) go through [playerMethodChannelName];
/// all state pushed *from* native arrives via [playerEventChannelName]
/// as a continuous event stream.
class NativePlayerDataSource {
  NativePlayerDataSource()
      : _eventChannel = const EventChannel(playerEventChannelName) {
    _rawEventStream = _eventChannel.receiveBroadcastStream();
  }

  static const MethodChannel _methodChannel = MethodChannel(
    playerMethodChannelName,
  );

  final EventChannel _eventChannel;
  late final Stream<dynamic> _rawEventStream;

  /// Each native item is a map: `{ filePath, title, artist, album,
  /// albumArtUri, trackId, isRemoteAsset }`. `isRemoteAsset` tells the
  /// native side whether to treat `filePath` as a real file (Android)
  /// or an `ipod-library://` asset URL (iOS) - see Day 4's platform
  /// note on `Track.filePath`.
  Future<void> setQueue(
    List<Map<String, String?>> items,
    int startIndex,
  ) =>
      _methodChannel.invokeMethod<void>('setQueue', <String, dynamic>{
        'items': items,
        'startIndex': startIndex,
      });

  Future<void> play() => _methodChannel.invokeMethod<void>('play');
  Future<void> pause() => _methodChannel.invokeMethod<void>('pause');
  Future<void> stop() => _methodChannel.invokeMethod<void>('stop');
  Future<void> skipToNext() => _methodChannel.invokeMethod<void>('skipNext');
  Future<void> skipToPrevious() =>
      _methodChannel.invokeMethod<void>('skipPrevious');

  Future<void> moveQueueItem(int fromIndex, int toIndex) =>
      _methodChannel.invokeMethod<void>('moveQueueItem', <String, dynamic>{
        'fromIndex': fromIndex,
        'toIndex': toIndex,
      });

  Future<void> addToQueue(Map<String, String?> item) =>
      _methodChannel.invokeMethod<void>('addToQueue', <String, dynamic>{
        'item': item,
      });

  Future<void> seekTo(int positionMs) => _methodChannel.invokeMethod<void>(
        'seekTo',
        <String, dynamic>{'positionMs': positionMs},
      );

  Future<void> setPlaybackSpeed(double speed) =>
      _methodChannel.invokeMethod<void>(
        'setPlaybackSpeed',
        <String, dynamic>{'speed': speed},
      );

  /// [mode] is one of 'off' | 'one' | 'all' - native maps this to its
  /// own repeat-mode constants (ExoPlayer's REPEAT_MODE_*, or manual
  /// AVQueuePlayer looping on iOS).
  Future<void> setShuffleModeEnabled(bool enabled) =>
      _methodChannel.invokeMethod<void>(
        'setShuffleModeEnabled',
        <String, dynamic>{'enabled': enabled},
      );

  Future<void> setRepeatMode(String mode) => _methodChannel.invokeMethod<void>(
        'setRepeatMode',
        <String, dynamic>{'mode': mode},
      );

  /// [durationMs] null cancels any active timer.
  Future<void> setSleepTimer(int? durationMs) =>
      _methodChannel.invokeMethod<void>(
        'setSleepTimer',
        <String, dynamic>{'durationMs': durationMs},
      );

  Future<int> getCurrentPositionMs() async {
    final int? result = await _methodChannel.invokeMethod<int>(
      'getCurrentPosition',
    );
    return result ?? 0;
  }

  /// Native ExoPlayer/AVQueuePlayer owns shuffle/repeat semantics and its
  /// own playlist position - this stream is how Dart finds out "which
  /// queue index is now current" without duplicating that logic.
  Stream<int> get currentIndexStream => _rawEventStream
      .where((dynamic e) => e is Map && e['type'] == 'currentIndexChanged')
      .map((dynamic e) => (e['index'] as num?)?.toInt() ?? -1);

  /// Native only ever plays "index N of the current queue" - shuffle and
  /// repeat *ordering* decisions are made Dart-side (see
  /// PlayerRepositoryImpl) and expressed to native purely as "play this
  /// specific index next," keeping native's job simple: play one item,
  /// report progress, report completion.
  Stream<PlaybackStatus> get statusStream => _rawEventStream
      .where((dynamic e) => e is Map && e['type'] == 'status')
      .map((dynamic e) => _parseStatus(e['value'] as String?));

  Stream<PlaybackProgress> get progressStream => _rawEventStream
      .where((dynamic e) => e is Map && e['type'] == 'progress')
      .map(
        (dynamic e) => PlaybackProgress(
          positionMs: (e['positionMs'] as num?)?.toInt() ?? 0,
          durationMs: (e['durationMs'] as num?)?.toInt() ?? 0,
        ),
      );

  /// Fired when native's current item naturally finishes - the
  /// repository uses this to advance the queue according to
  /// shuffle/repeat rules, and to trigger RecordTrackPlayedUseCase.
  Stream<void> get trackCompletedStream => _rawEventStream
      .where((dynamic e) => e is Map && e['type'] == 'trackCompleted')
      .map((dynamic _) {});

  PlaybackStatus _parseStatus(String? raw) {
    return switch (raw) {
      'buffering' => PlaybackStatus.buffering,
      'playing' => PlaybackStatus.playing,
      'paused' => PlaybackStatus.paused,
      'completed' => PlaybackStatus.completed,
      _ => PlaybackStatus.idle,
    };
  }
}
