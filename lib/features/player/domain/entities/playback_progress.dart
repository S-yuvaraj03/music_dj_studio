import 'package:equatable/equatable.dart';

/// Current position/duration, streamed from the native player at a
/// throttled interval (native side decides the interval - Dart just
/// renders whatever it receives).
class PlaybackProgress extends Equatable {
  const PlaybackProgress({
    required this.positionMs,
    required this.durationMs,
  });

  final int positionMs;
  final int durationMs;

  static const PlaybackProgress zero =
      PlaybackProgress(positionMs: 0, durationMs: 0);

  double get fraction => durationMs <= 0 ? 0 : positionMs / durationMs;

  @override
  List<Object?> get props => <Object?>[positionMs, durationMs];
}
