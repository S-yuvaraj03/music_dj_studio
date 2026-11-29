import 'package:flutter/services.dart';

import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/dj_deck_state.dart';

/// Phase 10c: real dual-deck native engine access. Every method now
/// takes a deckIndex (0 = Deck A, 1 = Deck B) - both decks mix together
/// in the native audio callback.
const String djEngineTestChannelName = 'com.musicdjstudio/dj_engine_test';
const String djEngineEventChannelName = 'com.musicdjstudio/dj_engine_events';

class DjEngineTestDataSource {
  const DjEngineTestDataSource();

  static const MethodChannel _channel = MethodChannel(djEngineTestChannelName);
  static const EventChannel _events = EventChannel(djEngineEventChannelName);

  // ONE shared broadcast stream for the whole app. On Android a second
  // platform listen on the same EventChannel REPLACES the first, so every
  // deck panel must listen to this shared stream - never create its own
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

  /// Decodes [filePath] (background thread, native side) and loads it
  /// into deck [deckIndex], starting playback immediately. Returns true
  /// if playback actually started.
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

  /// [gain] is 0.0 (silent) to 1.0 (full volume) - Phase 10d's
  /// crossfader will drive this per deck; exposed now so 10c's mixing
  /// core is already crossfader-ready.
  Future<void> setGain(int deckIndex, double gain) =>
      _channel.invokeMethod<void>(
        'setGain',
        <String, dynamic>{'deckIndex': deckIndex, 'gain': gain},
      );

  /// [rate]: 1.0 = normal speed, 1.08 = +8%. Speed and pitch change
  /// together (turntable-style); changing speed WITHOUT changing pitch
  /// would need time-stretching, which this engine does not do.
  Future<void> setRate(int deckIndex, double rate) =>
      _channel.invokeMethod<void>(
        'setRate',
        <String, dynamic>{'deckIndex': deckIndex, 'rate': rate},
      );

  /// [position]: 0.0 = all Deck A, 1.0 = all Deck B. The curve math runs
  /// natively; both decks' gains update atomically in one call.
  Future<void> setCrossfader(double position, CrossfaderCurve curve) =>
      _channel.invokeMethod<void>(
        'setCrossfader',
        <String, dynamic>{'position': position, 'curve': curve.nativeId},
      );

  /// Jumps deck [deckIndex] to [position] in the track. Click-free while
  /// audible; never changes play/pause.
  Future<void> seek(int deckIndex, Duration position) =>
      _channel.invokeMethod<void>(
        'seek',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'seconds': position.inMilliseconds / 1000.0,
        },
      );

  /// Live position / duration / playing state of every deck, pushed by
  /// the native engine (about 10x a second, and only when something
  /// changed).
  Stream<List<DjDeckState>> deckStates() => _deckStates;

  /// Stops BOTH decks - there is no per-deck stop in the native engine
  /// today (only play/pause), matching what Phase 10c actually needs.
  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
