import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import '../../../library/domain/entities/track.dart';

/// One song of a mix: the library track, and - if the user chose one - the
/// part of it to use.
class MixSong extends Equatable {
  const MixSong({
    required this.track,
    this.trimStartSeconds,
    this.trimEndSeconds,
  });

  final Track track;

  /// Where in the song to start / stop, in seconds. Null = no manual choice
  /// (the song's real start / end, or the automatic silence cut).
  final double? trimStartSeconds;
  final double? trimEndSeconds;

  double get durationSeconds => track.durationMs / 1000;

  bool get hasTrim => trimStartSeconds != null || trimEndSeconds != null;

  double get startSeconds => trimStartSeconds ?? 0;

  double get endSeconds => trimEndSeconds ?? durationSeconds;

  /// How much of the song is used.
  double get playedSeconds => math.max(0, endSeconds - startSeconds);

  MixSong withTrim({required double start, required double end}) {
    return MixSong(
      track: track,
      trimStartSeconds: start,
      trimEndSeconds: end,
    );
  }

  MixSong withoutTrim() => MixSong(track: track);

  @override
  List<Object?> get props =>
      <Object?>[track, trimStartSeconds, trimEndSeconds];
}
