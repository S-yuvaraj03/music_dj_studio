import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../library/domain/entities/track.dart';
import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/deck_effect.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/dj_deck_state.dart';
import '../../domain/entities/dj_levels.dart';
import '../../domain/entities/dj_limits.dart';
import '../../domain/entities/eq_band.dart';
import '../../domain/entities/sfx_pad.dart';
import '../../domain/entities/track_analysis.dart';
import '../../domain/entities/waveform_data.dart';
import '../../domain/repositories/dj_engine_repository.dart';
import '../datasources/native_dj_engine_datasource.dart';

class DjEngineRepositoryImpl implements DjEngineRepository {
  const DjEngineRepositoryImpl(this._native);

  final NativeDjEngineDataSource _native;

  @override
  Stream<List<DjDeckState>> get deckStates => _native.deckStates();

  @override
  Stream<DjLevels> get levels => _native.levels();

  @override
  Future<Result<TrackAnalysis>> loadTrack(DeckId deck, Track track) async {
    NativeLoadResult? loaded;
    final Result<void> result = await _guarded(() async {
      loaded = await _native.loadTrack(deck.index, track.filePath);
    });
    if (result case Error<void>(:final failure)) {
      return Error<TrackAnalysis>(failure);
    }
    final NativeLoadResult? reply = loaded;
    if (reply == null || !reply.started) {
      return const Error<TrackAnalysis>(
        NativeChannelFailure('The audio engine could not play this track.'),
      );
    }
    final Float32List? shape = reply.waveform;
    return Success<TrackAnalysis>(
      TrackAnalysis(
        bpm: reply.bpm,
        confidence: reply.bpmConfidence,
        firstBeat: Duration(
          milliseconds: (reply.firstBeatSeconds * 1000).round(),
        ),
        waveform: shape == null || shape.isEmpty
            ? null
            : WaveformData(
                values: shape,
                bucketsPerSecond: DjLimits.waveformBucketsPerSecond,
              ),
      ),
    );
  }

  @override
  Future<Result<void>> play(DeckId deck) =>
      _guarded(() => _native.play(deck.index));

  @override
  Future<Result<void>> pause(DeckId deck) =>
      _guarded(() => _native.pause(deck.index));

  @override
  Future<Result<void>> seek(DeckId deck, Duration position) =>
      _guarded(() => _native.seek(deck.index, position));

  @override
  Future<Result<void>> setChannelGain(DeckId deck, double gain) =>
      _guarded(() => _native.setGain(deck.index, gain));

  @override
  Future<Result<void>> setRate(DeckId deck, double rate) =>
      _guarded(() => _native.setRate(deck.index, rate));

  @override
  Future<Result<void>> setReverse(DeckId deck, bool reversed) =>
      _guarded(() => _native.setReverse(deck.index, reversed));

  @override
  Future<Result<void>> brake(DeckId deck, Duration duration) =>
      _guarded(() => _native.brake(deck.index, duration));

  @override
  Future<Result<void>> backspin(DeckId deck, Duration duration) =>
      _guarded(() => _native.backspin(deck.index, duration));

  @override
  Future<Result<void>> prepareSfx() => _guarded(_native.prepareSfx);

  @override
  Future<Result<void>> triggerSfxPad(SfxPad pad) =>
      _guarded(() => _native.triggerSfxPad(pad.index));

  @override
  Future<Result<void>> stopSfx() => _guarded(_native.stopSfx);

  @override
  Future<Result<void>> setSfxVolume(double volume) =>
      _guarded(() => _native.setSfxGain(volume));

  @override
  Future<Result<void>> setEqGain(DeckId deck, EqBand band, double gainDb) =>
      _guarded(() => _native.setEqGain(deck.index, band.index, gainDb));

  @override
  Future<Result<void>> setEqKill(DeckId deck, EqBand band, bool kill) =>
      _guarded(() => _native.setEqKill(deck.index, band.index, kill));

  @override
  Future<Result<void>> setFilter(DeckId deck, double value) =>
      _guarded(() => _native.setFilter(deck.index, value));

  @override
  Future<Result<void>> unloadTrack(DeckId deck) =>
      _guarded(() => _native.unloadTrack(deck.index));

  @override
  Future<Result<void>> setDeckEffect(
    DeckId deck,
    DeckEffectType type,
    double param,
    double amount,
    bool enabled,
  ) =>
      _guarded(
        () => _native.setEffect(deck.index, type.index, param, amount, enabled),
      );

  @override
  Future<Result<void>> setLoop(DeckId deck, Duration start, Duration length) =>
      _guarded(() => _native.setLoop(deck.index, start, length));

  @override
  Future<Result<void>> clearLoop(DeckId deck) =>
      _guarded(() => _native.clearLoop(deck.index));

  @override
  Future<Result<Duration>> getPosition(DeckId deck) async {
    double seconds = 0;
    final Result<void> result = await _guarded(() async {
      seconds = await _native.getPositionSeconds(deck.index);
    });
    if (result case Error<void>(:final failure)) {
      return Error<Duration>(failure);
    }
    return Success<Duration>(Duration(microseconds: (seconds * 1000000).round()));
  }

  @override
  Future<Result<void>> setCrossfader(double position, CrossfaderCurve curve) =>
      _guarded(() => _native.setCrossfader(position, curve));

  @override
  Future<Result<void>> setScreenAwake(bool awake) =>
      _guarded(() => _native.setScreenAwake(awake));

  @override
  Future<Result<void>> stopAll() => _guarded(_native.stop);

  /// Maps the two failures a channel call can legitimately produce onto a
  /// [Failure] with a readable message. Anything else is a real bug and is
  /// deliberately NOT caught here.
  Future<Result<void>> _guarded(Future<void> Function() action) async {
    try {
      await action();
      return const Success<void>(null);
    } on MissingPluginException {
      return const Error<void>(
        NativeChannelFailure(
          'The DJ engine is not available on this platform yet.',
        ),
      );
    } on PlatformException catch (e) {
      return Error<void>(
        NativeChannelFailure(
          e.message ?? 'The DJ engine reported an error (${e.code}).',
        ),
      );
    }
  }
}
