import 'package:flutter/services.dart';

import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/dj_deck_state.dart';

/// Channel names - must match MainActivity.kt exactly. The method channel
/// keeps its Phase 10a "test" name: renaming it would mean touching the
/// native side for no functional gain.
const String djEngineMethodChannelName = 'com.musicdjstudio/dj_engine_test';
const String djEngineEventChannelName = 'com.musicdjstudio/dj_engine_events';

/// The only class that talks to the native Oboe/C++ DJ engine.
class NativeDjEngineDataSource {
  const NativeDjEngineDataSource();

  static const MethodChannel _channel =
      MethodChannel(djEngineMethodChannelName);
  static const EventChannel _events = EventChannel(djEngineEventChannelName);

  // ONE shared broadcast stream for the whole app. On Android a second
  // platform listen on the same EventChannel REPLACES the first, so every
  // listener must share this stream - never create its own
  // receiveBroadcastStream().
  static final Stream<List<DjDeckState>> _deckStates =
      _events.receiveBroadcastStream().map(_parseDeckStates);

  static List<DjDeckState> _parseDeckStates(dynamic raw) {
    final List<dynamic> decks = raw as List<dynamic>;
    return decks.map((dynamic item) {
      final Map<Object?, Object?> m = item as Map<Object?, Object?>;
      return DjDeckState(
        deckIndex: m['deckIndex']! as int,
        position: _secondsToDuration(m['positionSeconds']! as double),
        duration: _secondsToDuration(m['durationSeconds']! as double),
        isPlaying: m['isPlaying']! as bool,
      );
    }).toList();
  }

  static Duration _secondsToDuration(double seconds) =>
      Duration(milliseconds: (seconds * 1000).round());

  Stream<List<DjDeckState>> deckStates() => _deckStates;

  /// Decodes [filePath] (background thread, native side) and starts it on
  /// [deckIndex]. Returns false if playback could not start.
  Future<bool> loadTrack(int deckIndex, String filePath) async {
    final bool? result = await _channel.invokeMethod<bool>(
      'loadTrack',
      <String, dynamic>{'deckIndex': deckIndex, 'filePath': filePath},
    );
    return result ?? false;
  }

  Future<void> play(int deckIndex) => _channel.invokeMethod<void>(
        'play',
        <String, dynamic>{'deckIndex': deckIndex},
      );

  Future<void> pause(int deckIndex) => _channel.invokeMethod<void>(
        'pause',
        <String, dynamic>{'deckIndex': deckIndex},
      );

  Future<void> seek(int deckIndex, Duration position) =>
      _channel.invokeMethod<void>(
        'seek',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'seconds': position.inMilliseconds / 1000.0,
        },
      );

  Future<void> setGain(int deckIndex, double gain) =>
      _channel.invokeMethod<void>(
        'setGain',
        <String, dynamic>{'deckIndex': deckIndex, 'gain': gain},
      );

  Future<void> setRate(int deckIndex, double rate) =>
      _channel.invokeMethod<void>(
        'setRate',
        <String, dynamic>{'deckIndex': deckIndex, 'rate': rate},
      );

  Future<void> setCrossfader(double position, CrossfaderCurve curve) =>
      _channel.invokeMethod<void>(
        'setCrossfader',
        <String, dynamic>{'position': position, 'curve': curve.nativeId},
      );

  Future<void> setScreenAwake(bool awake) => _channel.invokeMethod<void>(
        'setKeepScreenOn',
        <String, dynamic>{'enabled': awake},
      );

  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
