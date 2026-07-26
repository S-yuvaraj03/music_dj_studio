import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_progress.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_status.dart';
import 'package:music_dj_studio/features/player/domain/entities/player_queue.dart';

sealed class PlayerEvent extends Equatable {
  const PlayerEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Dispatched once, high in the widget tree, so playback state/progress
/// keep updating even while the mini-player/full-player aren't visible.
final class PlayerStreamsSubscribed extends PlayerEvent {
  const PlayerStreamsSubscribed();
}

final class PlayerQueueRequested extends PlayerEvent {
  const PlayerQueueRequested({required this.tracks, required this.startIndex});

  final List<Track> tracks;
  final int startIndex;

  @override
  List<Object?> get props => <Object?>[tracks, startIndex];
}

final class PlayerPlayPauseToggled extends PlayerEvent {
  const PlayerPlayPauseToggled();
}

final class PlayerSeekRequested extends PlayerEvent {
  const PlayerSeekRequested(this.positionMs);

  final int positionMs;

  @override
  List<Object?> get props => <Object?>[positionMs];
}

final class PlayerSkipNextRequested extends PlayerEvent {
  const PlayerSkipNextRequested();
}

final class PlayerSkipPreviousRequested extends PlayerEvent {
  const PlayerSkipPreviousRequested();
}

final class PlayerShuffleToggled extends PlayerEvent {
  const PlayerShuffleToggled();
}

final class PlayerRepeatModeCycled extends PlayerEvent {
  const PlayerRepeatModeCycled();
}

final class PlayerSpeedChanged extends PlayerEvent {
  const PlayerSpeedChanged(this.speed);

  final double speed;

  @override
  List<Object?> get props => <Object?>[speed];
}

final class PlayerSleepTimerSet extends PlayerEvent {
  const PlayerSleepTimerSet(this.duration);

  final Duration? duration;

  @override
  List<Object?> get props => <Object?>[duration];
}

final class PlayerBookmarkAdded extends PlayerEvent {
  const PlayerBookmarkAdded({this.label});

  final String? label;

  @override
  List<Object?> get props => <Object?>[label];
}

final class PlayerQueueItemReordered extends PlayerEvent {
  const PlayerQueueItemReordered({
    required this.fromIndex,
    required this.toIndex,
  });

  final int fromIndex;
  final int toIndex;

  @override
  List<Object?> get props => <Object?>[fromIndex, toIndex];
}

final class PlayerTrackAddedToQueue extends PlayerEvent {
  const PlayerTrackAddedToQueue(this.track);

  final Track track;

  @override
  List<Object?> get props => <Object?>[track];
}

/// Internal - dispatched by the BLoC's own stream subscriptions, not by
/// widgets, so all state changes still flow through a single event
/// pipeline rather than calling `emit` directly from a subscription
/// callback.
final class PlayerStatusChanged extends PlayerEvent {
  const PlayerStatusChanged(this.status);

  final PlaybackStatus status;

  @override
  List<Object?> get props => <Object?>[status];
}

final class PlayerProgressChanged extends PlayerEvent {
  const PlayerProgressChanged(this.progress);

  final PlaybackProgress progress;

  @override
  List<Object?> get props => <Object?>[progress];
}

final class PlayerQueueChanged extends PlayerEvent {
  const PlayerQueueChanged(this.queue);

  final PlayerQueue queue;

  @override
  List<Object?> get props => <Object?>[queue];
}
