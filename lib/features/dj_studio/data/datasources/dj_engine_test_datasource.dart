import 'package:flutter/services.dart';

import '../../domain/entities/crossfader_curve.dart';

/// Phase 10c: real dual-deck native engine access. Every method now
/// takes a deckIndex (0 = Deck A, 1 = Deck B) - both decks mix together
/// in the native audio callback.
const String djEngineTestChannelName = 'com.musicdjstudio/dj_engine_test';

class DjEngineTestDataSource {
  const DjEngineTestDataSource();

  static const MethodChannel _channel = MethodChannel(djEngineTestChannelName);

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

  /// [position]: 0.0 = all Deck A, 1.0 = all Deck B. The curve math runs
  /// natively; both decks' gains update atomically in one call.
  Future<void> setCrossfader(double position, CrossfaderCurve curve) =>
      _channel.invokeMethod<void>(
        'setCrossfader',
        <String, dynamic>{'position': position, 'curve': curve.nativeId},
      );

  /// Stops BOTH decks - there is no per-deck stop in the native engine
  /// today (only play/pause), matching what Phase 10c actually needs.
  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
