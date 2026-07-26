import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';

/// Single reusable entry point for "play this list of tracks starting
/// at this one." Every screen that lets a user tap a track to play it
/// (Library, Search, Album detail, Home carousels, Up Next) calls this
/// one method instead of each constructing its own
/// `PlayerQueueRequested` event - this is the actual fix for the
/// boilerplate duplication: the *widget* (TrackListTile) handles
/// rendering, this extension handles the one line of business dispatch,
/// and neither needs to change when the other does.
extension PlaybackLauncherX on BuildContext {
  void playTrackList(List<Track> tracks, int startIndex) {
    read<PlayerBloc>().add(
      PlayerQueueRequested(tracks: tracks, startIndex: startIndex),
    );
  }
}
