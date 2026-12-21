import 'package:equatable/equatable.dart';

import 'waveform_data.dart';

/// What the engine worked out about a track when it loaded.
class TrackAnalysis extends Equatable {
  const TrackAnalysis({
    required this.bpm,
    required this.confidence,
    required this.firstBeat,
    this.waveform,
  });

  /// No analysis available.
  const TrackAnalysis.unknown()
      : bpm = 0,
        confidence = 0,
        firstBeat = Duration.zero,
        waveform = null;

  /// Beats per minute; 0 when no reliable tempo was found. Reported inside
  /// a 75-150 window: the true tempo may be double or half (see the x2 / /2
  /// controls).
  final double bpm;

  /// 0..1 - how steady the beat is. Low means "treat the BPM as a guess".
  final double confidence;

  /// Where the first beat falls, from the start of the track.
  final Duration firstBeat;

  /// The track's shape for drawing; null when it could not be computed.
  final WaveformData? waveform;

  bool get hasTempo => bpm > 0;

  @override
  List<Object?> get props => <Object?>[bpm, confidence, firstBeat, waveform];
}
