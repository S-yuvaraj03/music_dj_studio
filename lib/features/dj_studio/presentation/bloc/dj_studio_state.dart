import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../../../library/domain/entities/track.dart';
import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/beat_grid.dart';
import '../../domain/entities/deck_effect.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/dj_deck_state.dart';
import '../../domain/entities/deck_page.dart';
import '../../domain/entities/eq_settings.dart';
import '../../domain/entities/hot_cues.dart';
import '../../domain/entities/track_analysis.dart';

/// Everything the screen shows about ONE deck.
class DjDeckViewState extends Equatable {
  const DjDeckViewState({
    this.track,
    this.engine,
    this.channelGain = 1.0,
    this.rate = 1.0,
    this.isLoading = false,
    this.analysis,
    this.bpmOctave = 0,
    this.eq = const EqSettings(),
    this.filter = 0.0,
    this.effect = const DeckEffectSettings(),
    this.quantize = false,
    this.page = DeckPage.transport,
    this.cues = const HotCues(),
    this.loopBeats,
    this.cueClearMode = false,
    this.waveformZoomed = false,
    this.loopStart,
    this.loopLength,
  });

  final Track? track;

  /// Latest position / duration / play state reported by the engine.
  final DjDeckState? engine;

  final double channelGain;
  final double rate;
  final bool isLoading;

  /// What the engine worked out about the loaded track (tempo).
  final TrackAnalysis? analysis;

  /// The user's x2 / /2 correction of the detected tempo: -1, 0 or +1
  /// octaves. Octave errors are inherent to tempo detection.
  final int bpmOctave;

  /// The deck's EQ as the user set it (knob positions and kill switches).
  final EqSettings eq;

  /// Sweep filter: -1 = low-pass, 0 = off, +1 = high-pass.
  final double filter;

  /// The deck's echo / reverb / flanger as the user set it.
  final DeckEffectSettings effect;

  /// Quantize: hot cues and loops snap to the nearest beat when they are set.
  final bool quantize;

  /// Which controls the deck shows in its lower area.
  final DeckPage page;

  /// The deck's hot cues for the track on it (saved with the song).
  final HotCues cues;

  /// Length in beats of the loop the user last asked for. Whether a loop is
  /// running right now is [isLooping] - the engine can end a loop on its own.
  final double? loopBeats;

  /// While on, tapping a cue pad clears it instead of triggering it.
  final bool cueClearMode;

  /// Whether the waveform shows the scrolling zoomed view instead of the whole track.
  final bool waveformZoomed;

  /// Where the loop the user last asked for starts, and how long it is (track
  /// time), for drawing it on the waveform.
  final Duration? loopStart;
  final Duration? loopLength;

  bool get hasTrack => track != null;
  Duration get position => engine?.position ?? Duration.zero;
  Duration get duration => engine?.duration ?? Duration.zero;
  bool get isPlaying => engine?.isPlaying ?? false;
  bool get isReversed => engine?.isReversed ?? false;
  bool get isLooping => engine?.isLooping ?? false;

  /// The deck with its song taken off (eject): everything that belonged to
  /// the song is gone; the deck's own settings (volume, speed, EQ, filter,
  /// effect, quantize, page) stay as they were.
  DjDeckViewState ejected() {
    return DjDeckViewState(
      channelGain: channelGain,
      rate: rate,
      eq: eq,
      filter: filter,
      effect: effect,
      quantize: quantize,
      page: page,
    );
  }

  /// The song's beats, from its tempo (octave correction included) and first
  /// beat; null when no tempo is known.
  BeatGrid? get beatGrid {
    final double? tempo = bpm;
    final TrackAnalysis? a = analysis;
    if (tempo == null || a == null) return null;
    return BeatGrid(bpm: tempo, firstBeat: a.firstBeat);
  }

  /// Track tempo after the user's octave correction; null when unknown.
  double? get bpm {
    final TrackAnalysis? a = analysis;
    if (a == null || !a.hasTempo) return null;
    final double octaveFactor = bpmOctave > 0 ? 2.0 : (bpmOctave < 0 ? 0.5 : 1.0);
    return a.bpm * octaveFactor;
  }

  /// Tempo at the deck's current speed setting; null when unknown.
  double? get playingBpm {
    final double? base = bpm;
    return base == null ? null : base * rate;
  }

  DjDeckViewState copyWith({
    Track? track,
    DjDeckState? engine,
    double? channelGain,
    double? rate,
    bool? isLoading,
    TrackAnalysis? analysis,
    int? bpmOctave,
    EqSettings? eq,
    double? filter,
    DeckEffectSettings? effect,
    bool? quantize,
    DeckPage? page,
    HotCues? cues,
    double? loopBeats,
    bool? cueClearMode,
    bool? waveformZoomed,
    Duration? loopStart,
    Duration? loopLength,
  }) {
    return DjDeckViewState(
      track: track ?? this.track,
      engine: engine ?? this.engine,
      channelGain: channelGain ?? this.channelGain,
      rate: rate ?? this.rate,
      isLoading: isLoading ?? this.isLoading,
      analysis: analysis ?? this.analysis,
      bpmOctave: bpmOctave ?? this.bpmOctave,
      eq: eq ?? this.eq,
      filter: filter ?? this.filter,
      effect: effect ?? this.effect,
      quantize: quantize ?? this.quantize,
      page: page ?? this.page,
      cues: cues ?? this.cues,
      loopBeats: loopBeats ?? this.loopBeats,
      cueClearMode: cueClearMode ?? this.cueClearMode,
      waveformZoomed: waveformZoomed ?? this.waveformZoomed,
      loopStart: loopStart ?? this.loopStart,
      loopLength: loopLength ?? this.loopLength,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[
        track,
        engine,
        channelGain,
        rate,
        isLoading,
        analysis,
        bpmOctave,
        eq,
        filter,
        effect,
        quantize,
        page,
        cues,
        loopBeats,
        cueClearMode,
        waveformZoomed,
        loopStart,
        loopLength,
      ];
}

class DjStudioState extends Equatable {
  const DjStudioState({
    this.deckA = const DjDeckViewState(),
    this.deckB = const DjDeckViewState(),
    this.crossfaderPosition = 0.5,
    this.curve = CrossfaderCurve.linear,
    this.availableTracks = const <Track>[],
    this.isEngineAvailable = true,
    this.sfxVolume = 0.8,
    this.isSfxReady = false,
    this.failure,
  });

  final DjDeckViewState deckA;
  final DjDeckViewState deckB;

  /// 0.0 = all Deck A, 1.0 = all Deck B.
  final double crossfaderPosition;
  final CrossfaderCurve curve;

  /// The library, for the track picker.
  final List<Track> availableTracks;

  /// False on platforms where the native DJ engine does not exist (yet).
  final bool isEngineAvailable;

  /// Sound-effect pad volume, 0..1.
  final double sfxVolume;

  /// True once the pad sounds exist and the audio output is open.
  final bool isSfxReady;

  /// The latest failure not yet shown to the user.
  final Failure? failure;

  DjDeckViewState deck(DeckId id) => switch (id) {
        DeckId.a => deckA,
        DeckId.b => deckB,
      };

  DjStudioState withDeck(DeckId id, DjDeckViewState value) => switch (id) {
        DeckId.a => copyWith(deckA: value),
        DeckId.b => copyWith(deckB: value),
      };

  DjStudioState copyWith({
    DjDeckViewState? deckA,
    DjDeckViewState? deckB,
    double? crossfaderPosition,
    CrossfaderCurve? curve,
    List<Track>? availableTracks,
    bool? isEngineAvailable,
    double? sfxVolume,
    bool? isSfxReady,
    Failure? failure,
    bool clearFailure = false,
  }) {
    return DjStudioState(
      deckA: deckA ?? this.deckA,
      deckB: deckB ?? this.deckB,
      crossfaderPosition: crossfaderPosition ?? this.crossfaderPosition,
      curve: curve ?? this.curve,
      availableTracks: availableTracks ?? this.availableTracks,
      isEngineAvailable: isEngineAvailable ?? this.isEngineAvailable,
      sfxVolume: sfxVolume ?? this.sfxVolume,
      isSfxReady: isSfxReady ?? this.isSfxReady,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        deckA,
        deckB,
        crossfaderPosition,
        curve,
        availableTracks,
        isEngineAvailable,
        sfxVolume,
        isSfxReady,
        failure,
      ];
}
