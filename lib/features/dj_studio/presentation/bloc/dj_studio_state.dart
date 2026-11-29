import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../../../library/domain/entities/track.dart';
import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/dj_deck_state.dart';

/// Everything the screen shows about ONE deck.
class DjDeckViewState extends Equatable {
  const DjDeckViewState({
    this.track,
    this.engine,
    this.channelGain = 1.0,
    this.rate = 1.0,
    this.isLoading = false,
  });

  final Track? track;

  /// Latest position / duration / play state reported by the engine.
  final DjDeckState? engine;

  final double channelGain;
  final double rate;
  final bool isLoading;

  bool get hasTrack => track != null;
  Duration get position => engine?.position ?? Duration.zero;
  Duration get duration => engine?.duration ?? Duration.zero;
  bool get isPlaying => engine?.isPlaying ?? false;

  DjDeckViewState copyWith({
    Track? track,
    DjDeckState? engine,
    double? channelGain,
    double? rate,
    bool? isLoading,
  }) {
    return DjDeckViewState(
      track: track ?? this.track,
      engine: engine ?? this.engine,
      channelGain: channelGain ?? this.channelGain,
      rate: rate ?? this.rate,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[track, engine, channelGain, rate, isLoading];
}

class DjStudioState extends Equatable {
  const DjStudioState({
    this.deckA = const DjDeckViewState(),
    this.deckB = const DjDeckViewState(),
    this.crossfaderPosition = 0.5,
    this.curve = CrossfaderCurve.linear,
    this.availableTracks = const <Track>[],
    this.isEngineAvailable = true,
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
        failure,
      ];
}
