import 'package:equatable/equatable.dart';

sealed class EngagementEvent extends Equatable {
  const EngagementEvent();

  @override
  List<Object?> get props => <Object?>[];
}

final class EngagementLoadRequested extends EngagementEvent {
  const EngagementLoadRequested();
}

final class EngagementToggleFavoriteRequested extends EngagementEvent {
  const EngagementToggleFavoriteRequested(this.trackId);

  final String trackId;

  @override
  List<Object?> get props => <Object?>[trackId];
}

/// Temporary stand-in for real playback (Day 7) - tapping a track
/// records a "play" so Recently Played / Most Played are testable
/// before the Player feature exists. Day 7 will call the same
/// RecordTrackPlayedUseCase from the real playback start point instead.
final class EngagementTrackTappedForPlayback extends EngagementEvent {
  const EngagementTrackTappedForPlayback(this.trackId);

  final String trackId;

  @override
  List<Object?> get props => <Object?>[trackId];
}
