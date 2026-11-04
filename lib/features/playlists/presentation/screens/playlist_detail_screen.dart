import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/widgets/track_list_tile.dart';
import '../../../library/domain/entities/track.dart';
import '../../../library/domain/usecases/get_all_tracks_usecase.dart';
import '../../../player/presentation/player_context_x.dart';
import '../../domain/entities/playlist.dart';
import '../bloc/playlists_bloc.dart';
import '../bloc/playlists_event.dart';

/// Shows a playlist's actual songs, playable, reorderable, removable -
/// this was the missing piece: playlists could be created, but nothing
/// let you open one and play what's inside it.
class PlaylistDetailScreen extends StatefulWidget {
  const PlaylistDetailScreen({required this.playlist, super.key});

  final Playlist playlist;

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  late Future<Result<List<Track>>> _tracksFuture;

  @override
  void initState() {
    super.initState();
    _tracksFuture = getIt<GetAllTracksUseCase>()(const NoParams());
  }

  void _reload() {
    setState(() {
      _tracksFuture = getIt<GetAllTracksUseCase>()(const NoParams());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.playlist.name)),
      body: FutureBuilder<Result<List<Track>>>(
        future: _tracksFuture,
        builder: (
          BuildContext context,
          AsyncSnapshot<Result<List<Track>>> snapshot,
        ) {
          if (!snapshot.hasData && !snapshot.hasError) {
            return const Center(child: CircularProgressIndicator());
          }

          // Explicit error handling - shows a real retry path instead
          // of letting a failure disappear silently.
          if (snapshot.hasError || snapshot.data is Error<List<Track>>) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spacingLg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.error_outline, size: 48),
                    const SizedBox(height: AppConstants.spacingMd),
                    const Text("Could not load this playlist's songs."),
                    const SizedBox(height: AppConstants.spacingMd),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final List<Track> allTracks =
              (snapshot.data! as Success<List<Track>>).data;
          final Map<String, Track> tracksById = <String, Track>{
            for (final Track t in allTracks) t.id: t,
          };

          // trackIds is the playlist's real order - map to Track
          // objects in that same order, silently skipping any track
          // that's since been deleted from the device rather than
          // crashing the whole screen over one missing file.
          final List<Track> playlistTracks = widget.playlist.trackIds
              .map((String id) => tracksById[id])
              .whereType<Track>()
              .toList();

          if (playlistTracks.isEmpty) {
            return const Center(
              child: Text('No songs in this playlist yet.'),
            );
          }

          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(AppConstants.spacingMd),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${playlistTracks.length} tracks',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () =>
                          context.playTrackList(playlistTracks, 0),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Play All'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  itemCount: playlistTracks.length,
                  itemBuilder: (BuildContext context, int index) {
                    final Track track = playlistTracks[index];
                    return Row(
                      key: ValueKey<String>(track.id),
                      children: <Widget>[
                        Expanded(
                          child: TrackListTile(
                            track: track,
                            onTap: () =>
                                context.playTrackList(playlistTracks, index),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          tooltip: 'Remove from playlist',
                          onPressed: () => context.read<PlaylistsBloc>().add(
                                PlaylistsRemoveTrackRequested(
                                  playlistId: widget.playlist.id,
                                  trackId: track.id,
                                ),
                              ),
                        ),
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
                    final List<String> reorderedIds = List<String>.of(
                      playlistTracks.map((Track t) => t.id),
                    );
                    final String moved = reorderedIds.removeAt(oldIndex);
                    reorderedIds.insert(adjustedNew, moved);

                    context.read<PlaylistsBloc>().add(
                          PlaylistsReorderTracksRequested(
                            playlistId: widget.playlist.id,
                            orderedTrackIds: reorderedIds,
                          ),
                        );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
