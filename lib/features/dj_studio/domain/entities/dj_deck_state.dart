import 'package:equatable/equatable.dart';

/// Live state of one DJ deck, pushed by the native engine.
class DjDeckState extends Equatable {
  const DjDeckState({
    required this.deckIndex,
    required this.position,
    required this.duration,
    required this.isPlaying,
    this.isReversed = false,
    this.isLooping = false,
  });

  /// 0 = Deck A, 1 = Deck B.
  final int deckIndex;

  /// Position inside the track (not affected by playback speed).
  final Duration position;

  /// Zero until a track is loaded.
  final Duration duration;

  /// The REQUESTED transport state: false while paused, and false again
  /// once the track has played to its end (or a brake has stopped it).
  final bool isPlaying;

  /// True while the deck is set to play backwards.
  final bool isReversed;

  /// True while a loop is active. The engine ends a loop by itself when you
  /// seek out of it, so this is read from the engine, not assumed.
  final bool isLooping;

  @override
  List<Object?> get props => <Object?>[
        deckIndex,
        position,
        duration,
        isPlaying,
        isReversed,
        isLooping,
      ];
}
