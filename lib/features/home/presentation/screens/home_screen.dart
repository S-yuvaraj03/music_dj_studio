import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/engagement_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/engagement_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/engagement_state.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';
import 'package:music_dj_studio/features/playlists/presentation/screens/playlists_screen.dart';

/// Home tab - now with real content (Day 6), replacing Day 2's
/// placeholder as planned: Favorites, Recently Played, Most Played, and
/// a link into Playlists.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<EngagementBloc>(
      create: (_) =>
          getIt<EngagementBloc>()..add(const EngagementLoadRequested()),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.queue_music),
            tooltip: 'Playlists',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PlaylistsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: BlocBuilder<EngagementBloc, EngagementState>(
        builder: (BuildContext context, EngagementState state) {
          if (state.isLoading &&
              state.favorites.isEmpty &&
              state.recentlyPlayed.isEmpty &&
              state.mostPlayed.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.symmetric(
              vertical: AppConstants.spacingMd,
            ),
            children: <Widget>[
              _TrackSection(
                title: 'Recently Played',
                tracks: state.recentlyPlayed,
                favoriteTrackIds: state.favoriteTrackIds,
                emptyText: 'Songs you play will show up here.',
              ),
              _TrackSection(
                title: 'Most Played',
                tracks: state.mostPlayed,
                favoriteTrackIds: state.favoriteTrackIds,
                emptyText: 'Your most-played songs will show up here.',
              ),
              _TrackSection(
                title: 'Favorites',
                tracks: state.favorites,
                favoriteTrackIds: state.favoriteTrackIds,
                emptyText: 'Tap the heart on a song to favorite it.',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TrackSection extends StatelessWidget {
  const _TrackSection({
    required this.title,
    required this.tracks,
    required this.favoriteTrackIds,
    required this.emptyText,
  });

  final String title;
  final List<Track> tracks;
  final Set<String> favoriteTrackIds;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.spacingMd,
        vertical: AppConstants.spacingSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppConstants.spacingSm),
          if (tracks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppConstants.spacingSm,
              ),
              child: Text(
                emptyText,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: tracks.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppConstants.spacingSm),
                itemBuilder: (BuildContext context, int index) {
                  final Track track = tracks[index];
                  final bool isFavorite = favoriteTrackIds.contains(track.id);

                  return SizedBox(
                    width: 220,
                    child: Card(
                      child: ListTile(
                        dense: true,
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // Day 7: tapping now starts real playback,
                        // queuing this carousel's tracks starting at the
                        // tapped one. Play-count/Recently-Played
                        // recording is now automatic via PlayerBloc, so
                        // the Day 6 manual simulate-trigger is removed.
                        onTap: () => context.read<PlayerBloc>().add(
                              PlayerQueueRequested(
                                tracks: tracks,
                                startIndex: index,
                              ),
                            ),
                        trailing: IconButton(
                          icon: Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                            color: isFavorite ? Colors.redAccent : null,
                            size: 20,
                          ),
                          onPressed: () => context
                              .read<EngagementBloc>()
                              .add(EngagementToggleFavoriteRequested(track.id)),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
