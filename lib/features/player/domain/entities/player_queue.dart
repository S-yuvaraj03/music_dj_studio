import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/domain/entities/repeat_mode.dart';

/// The player's current queue - the ordered list of tracks plus which
/// index is playing, and shuffle/repeat state. This lives in the Player
/// feature's domain, but its `tracks` are `Track` entities from the
/// Library feature - that's a deliberate, narrow cross-feature domain
/// dependency (Player fundamentally needs to know what a Track *is* to
/// play one), unlike the broader repository/BLoC-level composition used
/// elsewhere (e.g. Home screen joining Engagement + Library at the
/// presentation layer).
class PlayerQueue extends Equatable {
  const PlayerQueue({
    this.tracks = const <Track>[],
    this.currentIndex = -1,
    this.shuffleEnabled = false,
    this.repeatMode = RepeatMode.off,
  });

  final List<Track> tracks;
  final int currentIndex;
  final bool shuffleEnabled;
  final RepeatMode repeatMode;

  bool get isEmpty => tracks.isEmpty;
  bool get hasCurrent => currentIndex >= 0 && currentIndex < tracks.length;

  Track? get currentTrack => hasCurrent ? tracks[currentIndex] : null;

  bool get hasNext =>
      repeatMode == RepeatMode.repeatAll ||
      repeatMode == RepeatMode.repeatOne ||
      currentIndex < tracks.length - 1;

  bool get hasPrevious =>
      repeatMode == RepeatMode.repeatAll || currentIndex > 0;

  PlayerQueue copyWith({
    List<Track>? tracks,
    int? currentIndex,
    bool? shuffleEnabled,
    RepeatMode? repeatMode,
  }) {
    return PlayerQueue(
      tracks: tracks ?? this.tracks,
      currentIndex: currentIndex ?? this.currentIndex,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[tracks, currentIndex, shuffleEnabled, repeatMode];
}
