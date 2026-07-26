import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/routing/app_route.dart';
import 'package:music_dj_studio/core/routing/app_router_x.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';

/// Single reusable entry point for "play this list of tracks starting
/// at this one." Every screen that lets a user tap a track to play it
/// (Library, Search, Album detail, Artist detail, Home carousels, Up
/// Next, Queue) calls this one method instead of each constructing its
/// own `PlayerQueueRequested` event.
///
/// Also navigates to the full Player screen - previously each screen
/// only dispatched playback and left the user wherever they were,
/// relying on them noticing the mini-player. Now tapping a track always
/// takes the user to the full player, consistently, everywhere.
extension PlaybackLauncherX on BuildContext {
  void playTrackList(List<Track> tracks, int startIndex) {
    read<PlayerBloc>().add(
      PlayerQueueRequested(tracks: tracks, startIndex: startIndex),
    );
    pushRoute(AppRoute.player);
  }
}
