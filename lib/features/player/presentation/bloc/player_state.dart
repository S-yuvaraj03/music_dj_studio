import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_progress.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_status.dart';
import 'package:music_dj_studio/features/player/domain/entities/player_queue.dart';

/// Single cohesive state - same pattern as `LibraryBrowseState`: status,
/// progress, and queue are three independently-updating facets of "what
/// the player is doing right now," not mutually exclusive branches.
class PlayerState extends Equatable {
  const PlayerState({
    this.status = PlaybackStatus.idle,
    this.progress = PlaybackProgress.zero,
    this.queue = const PlayerQueue(),
    this.playbackSpeed = 1.0,
    this.sleepTimerEndAt,
    this.lastFailure,
  });

  final PlaybackStatus status;
  final PlaybackProgress progress;
  final PlayerQueue queue;
  final double playbackSpeed;
  final DateTime? sleepTimerEndAt;

  /// Previously, a failed `playQueue()` call (native channel error,
  /// etc.) was silently discarded - the screen just showed "Nothing is
  /// playing" with zero indication anything went wrong. This field is
  /// what lets the UI surface that failure instead of going silent.
  final Failure? lastFailure;

  bool get isPlaying => status == PlaybackStatus.playing;
  bool get hasActiveTrack => queue.hasCurrent;

  PlayerState copyWith({
    PlaybackStatus? status,
    PlaybackProgress? progress,
    PlayerQueue? queue,
    double? playbackSpeed,
    DateTime? sleepTimerEndAt,
    bool clearSleepTimer = false,
    Failure? lastFailure,
    bool clearFailure = false,
  }) {
    return PlayerState(
      status: status ?? this.status,
      progress: progress ?? this.progress,
      queue: queue ?? this.queue,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      sleepTimerEndAt:
          clearSleepTimer ? null : (sleepTimerEndAt ?? this.sleepTimerEndAt),
      lastFailure: clearFailure ? null : (lastFailure ?? this.lastFailure),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        status,
        progress,
        queue,
        playbackSpeed,
        sleepTimerEndAt,
        lastFailure,
      ];
}
