import 'package:equatable/equatable.dart';

/// Live state of one DJ deck, pushed by the native engine.
class DjDeckState extends Equatable {
  const DjDeckState({
    required this.deckIndex,
    required this.position,
    required this.duration,
    required this.isPlaying,
  });

  /// 0 = Deck A, 1 = Deck B.
  final int deckIndex;

  /// Position inside the track (not affected by playback speed).
  final Duration position;

  /// Zero until a track is loaded.
  final Duration duration;

  /// The REQUESTED transport state: false while paused, and false again
  /// once the track has played to its end.
  final bool isPlaying;

  @override
  List<Object?> get props => <Object?>[deckIndex, position, duration, isPlaying];
}
