import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/widgets/track_list_tile.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/presentation/screens/search_screen.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_state.dart';

/// Full queue, reorderable, with a search-to-add option - moved out of
/// the Player screen entirely so that screen isn't flooded. Pushed as a
/// normal route, so the back button/gesture returns to the Player
/// screen the user came from - no extra state needed to "return where
/// they left."
class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Queue'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Add a song to the queue',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                // Reuses the exact same SearchScreen used everywhere
                // else - just in "add to queue" mode instead of
                // "play now" mode.
                builder: (_) => const SearchScreen(addToQueueMode: true),
              ),
            ),
          ),
        ],
      ),
      body: BlocBuilder<PlayerBloc, PlayerState>(
        builder: (BuildContext context, PlayerState state) {
          final List<Track> tracks = state.queue.tracks;
          final int currentIndex = state.queue.currentIndex;

          if (tracks.isEmpty) {
            return const Center(child: Text('Queue is empty.'));
          }

          return ReorderableListView.builder(
            itemCount: tracks.length,
            itemBuilder: (BuildContext context, int index) {
              return Row(
                key: ValueKey<String>('${tracks[index].id}-$index'),
                children: <Widget>[
                  Expanded(
                    child: TrackListTile(
                      track: tracks[index],
                      isPlaying: index == currentIndex,
                      onTap: () => context.read<PlayerBloc>().add(
                            PlayerQueueRequested(
                              tracks: tracks,
                              startIndex: index,
                            ),
                          ),
                    ),
                  ),
                  // Same drag-handle pattern as Library's Album list
                  // reorder (Day 5) - consistent gesture design across
                  // both features.
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppConstants.spacingSm,
                      ),
                      child: Icon(Icons.drag_handle),
                    ),
                  ),
                ],
              );
            },
            onReorder: (int oldIndex, int newIndex) {
              final int adjustedNew =
                  newIndex > oldIndex ? newIndex - 1 : newIndex;
              context.read<PlayerBloc>().add(
                    PlayerQueueItemReordered(
                      fromIndex: oldIndex,
                      toIndex: adjustedNew,
                    ),
                  );
            },
          );
        },
      ),
    );
  }
}
