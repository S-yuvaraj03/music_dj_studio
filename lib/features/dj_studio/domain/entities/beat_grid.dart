import 'package:equatable/equatable.dart';

/// Where the beats of a song fall, worked out from its tempo and the place of
/// its first beat. Beats come at a steady pace, so the grid is just
/// "[firstBeat] + n beats" - for any whole n (as long as the result is
/// inside the song).
class BeatGrid extends Equatable {
  const BeatGrid({required this.bpm, required this.firstBeat})
      : assert(bpm > 0, 'a beat grid needs a tempo');

  /// Beats per minute, as shown to the user (octave correction included).
  final double bpm;
  final Duration firstBeat;

  /// Microseconds from one beat to the next.
  double get periodMicros => 60000000 / bpm;

  /// The beat nearest to [position]. Never before the start of the song,
  /// and - when [limit] (the song's length) is given - never after its end.
  Duration snap(Duration position, {Duration? limit}) {
    final double period = periodMicros;
    final double origin = firstBeat.inMicroseconds.toDouble();

    double index = ((position.inMicroseconds - origin) / period).roundToDouble();

    // A beat before the start of the song does not exist: take the first one after it.
    final double lowest = (-origin / period).ceilToDouble();
    if (index < lowest) index = lowest;

    // ... and neither does one after its end: take the last one before it.
    if (limit != null) {
      final double highest =
          ((limit.inMicroseconds - origin) / period).floorToDouble();
      if (index > highest && highest >= lowest) index = highest;
    }
    return Duration(microseconds: (origin + index * period).round());
  }

  @override
  List<Object?> get props => <Object?>[bpm, firstBeat];
}
