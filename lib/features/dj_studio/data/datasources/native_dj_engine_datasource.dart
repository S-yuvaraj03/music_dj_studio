import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/dj_deck_state.dart';
import '../../domain/entities/dj_levels.dart';

/// Channel names - must match MainActivity.kt exactly. The method channel
/// keeps its Phase 10a "test" name: renaming it would mean touching the
/// native side for no functional gain.
const String djEngineMethodChannelName = 'com.musicdjstudio/dj_engine_test';
const String djEngineEventChannelName = 'com.musicdjstudio/dj_engine_events';
const String djEngineMeterChannelName = 'com.musicdjstudio/dj_engine_meters';

/// What the native side answers when a track is loaded.
typedef NativeLoadResult = ({
  bool started,
  double bpm,
  double bpmConfidence,
  double firstBeatSeconds,
  Float32List? waveform,
});

/// The only class that talks to the native Oboe/C++ DJ engine.
class NativeDjEngineDataSource {
  const NativeDjEngineDataSource();

  static const MethodChannel _channel =
      MethodChannel(djEngineMethodChannelName);
  static const EventChannel _events = EventChannel(djEngineEventChannelName);
  static const EventChannel _meterEvents =
      EventChannel(djEngineMeterChannelName);

  // Shared for the same reason as _deckStates below: one platform listen.
  static final Stream<DjLevels> _levels =
      _meterEvents.receiveBroadcastStream().map(_parseLevels);

  /// [raw] is 7 numbers: deck A left/right, deck B left/right, master
  /// left/right, clip flag (see getLevels in dj_mixer_core.h).
  static DjLevels _parseLevels(dynamic raw) {
    final List<dynamic> v = raw as List<dynamic>;
    double at(int index) => (v[index] as num).toDouble();
    return DjLevels(
      deckA: StereoLevel(at(0), at(1)),
      deckB: StereoLevel(at(2), at(3)),
      master: StereoLevel(at(4), at(5)),
      isClipping: at(6) > 0.5,
    );
  }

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
        isReversed: m['isReversed'] as bool? ?? false,
        isLooping: m['isLooping'] as bool? ?? false,
      );
    }).toList();
  }

  static Duration _secondsToDuration(double seconds) =>
      Duration(milliseconds: (seconds * 1000).round());

  Stream<DjLevels> levels() => _levels;

  Stream<List<DjDeckState>> deckStates() => _deckStates;

  /// Decodes [filePath] (background thread, native side), starts it on
  /// [deckIndex] and reports its tempo analysis. `started` is false if
  /// playback could not start.
  Future<NativeLoadResult> loadTrack(int deckIndex, String filePath) async {
    final Map<Object?, Object?>? reply =
        await _channel.invokeMapMethod<Object?, Object?>(
      'loadTrack',
      <String, dynamic>{'deckIndex': deckIndex, 'filePath': filePath},
    );
    return (
      started: reply?['started'] as bool? ?? false,
      bpm: (reply?['bpm'] as num?)?.toDouble() ?? 0.0,
      bpmConfidence: (reply?['bpmConfidence'] as num?)?.toDouble() ?? 0.0,
      firstBeatSeconds:
          (reply?['firstBeatSeconds'] as num?)?.toDouble() ?? 0.0,
      waveform: reply?['waveform'] as Float32List?,
    );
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

  Future<void> setReverse(int deckIndex, bool reversed) =>
      _channel.invokeMethod<void>(
        'setReverse',
        <String, dynamic>{'deckIndex': deckIndex, 'enabled': reversed},
      );

  Future<void> brake(int deckIndex, Duration duration) =>
      _channel.invokeMethod<void>(
        'brake',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'seconds': duration.inMilliseconds / 1000.0,
        },
      );

  Future<void> backspin(int deckIndex, Duration duration) =>
      _channel.invokeMethod<void>(
        'backspin',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'seconds': duration.inMilliseconds / 1000.0,
        },
      );

  Future<void> prepareSfx() => _channel.invokeMethod<void>('prepareSfx');

  Future<void> triggerSfxPad(int padIndex) => _channel.invokeMethod<void>(
        'triggerSfxPad',
        <String, dynamic>{'padIndex': padIndex},
      );

  Future<void> stopSfx() => _channel.invokeMethod<void>('stopSfx');

  Future<void> setSfxGain(double gain) => _channel.invokeMethod<void>(
        'setSfxGain',
        <String, dynamic>{'gain': gain},
      );

  Future<void> setEqGain(int deckIndex, int band, double gainDb) =>
      _channel.invokeMethod<void>(
        'setEqGain',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'band': band,
          'gainDb': gainDb,
        },
      );

  Future<void> setEqKill(int deckIndex, int band, bool kill) =>
      _channel.invokeMethod<void>(
        'setEqKill',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'band': band,
          'enabled': kill,
        },
      );

  Future<void> setFilter(int deckIndex, double value) =>
      _channel.invokeMethod<void>(
        'setFilter',
        <String, dynamic>{'deckIndex': deckIndex, 'value': value},
      );

  Future<void> unloadTrack(int deckIndex) => _channel.invokeMethod<void>(
        'unloadTrack',
        <String, dynamic>{'deckIndex': deckIndex},
      );

  Future<void> setEffect(
    int deckIndex,
    int type,
    double param,
    double amount,
    bool enabled,
  ) =>
      _channel.invokeMethod<void>(
        'setEffect',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'type': type,
          'param': param,
          'amount': amount,
          'enabled': enabled,
        },
      );

  Future<void> setLoop(
    int deckIndex,
    Duration start,
    Duration length,
  ) =>
      _channel.invokeMethod<void>(
        'setLoop',
        <String, dynamic>{
          'deckIndex': deckIndex,
          'startSeconds': start.inMicroseconds / 1000000.0,
          'lengthSeconds': length.inMicroseconds / 1000000.0,
        },
      );

  Future<void> clearLoop(int deckIndex) => _channel.invokeMethod<void>(
        'clearLoop',
        <String, dynamic>{'deckIndex': deckIndex},
      );

  /// The exact playhead position of [deckIndex], in seconds.
  Future<double> getPositionSeconds(int deckIndex) async {
    final double? seconds = await _channel.invokeMethod<double>(
      'getPosition',
      <String, dynamic>{'deckIndex': deckIndex},
    );
    return seconds ?? 0.0;
  }

  Future<void> setScreenAwake(bool awake) => _channel.invokeMethod<void>(
        'setKeepScreenOn',
        <String, dynamic>{'enabled': awake},
      );

  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
