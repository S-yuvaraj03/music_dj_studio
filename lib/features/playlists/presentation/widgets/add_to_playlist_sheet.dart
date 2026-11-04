import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../domain/entities/playlist.dart';
import '../bloc/playlists_bloc.dart';
import '../bloc/playlists_event.dart';
import '../bloc/playlists_state.dart';

/// Single reusable "add these track(s) to a playlist" bottom sheet -
/// used both for a single track's context action and for multi-select
/// bulk actions, so the picker UI and the add-loop logic exist in
/// exactly one place rather than being duplicated per call site.
Future<void> showAddToPlaylistSheet(
  BuildContext context, {
  required List<String> trackIds,
}) async {
  final PlaylistsBloc bloc = getIt<PlaylistsBloc>()
    ..add(const PlaylistsLoadRequested());

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) {
      return BlocProvider<PlaylistsBloc>.value(
        value: bloc,
        child: _AddToPlaylistSheetBody(trackIds: trackIds),
      );
    },
  );
}

class _AddToPlaylistSheetBody extends StatelessWidget {
  const _AddToPlaylistSheetBody({required this.trackIds});

  final List<String> trackIds;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: BlocBuilder<PlaylistsBloc, PlaylistsState>(
        builder: (BuildContext context, PlaylistsState state) {
          return switch (state) {
            PlaylistsInitial() => const Padding(
                padding: EdgeInsets.all(AppConstants.spacingLg),
                child: Center(child: CircularProgressIndicator()),
              ),
            PlaylistsFailureState(:final failure) => Padding(
                padding: const EdgeInsets.all(AppConstants.spacingLg),
                child: Text('Could not load playlists: ${failure.message}'),
              ),
            PlaylistsLoaded(:final playlists) =>
              _buildPlaylistPicker(context, playlists),
          };
        },
      ),
    );
  }

  Widget _buildPlaylistPicker(BuildContext context, List<Playlist> playlists) {
    if (playlists.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppConstants.spacingLg),
        child: Text(
          'No playlists yet. Create one first from the Playlists screen.',
        ),
      );
    }

    return ListView(
      shrinkWrap: true,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Text(
            trackIds.length == 1
                ? 'Add song to playlist'
                : 'Add ${trackIds.length} songs to playlist',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        ...playlists.map(
          (Playlist playlist) => ListTile(
            leading: const Icon(Icons.queue_music),
            title: Text(playlist.name),
            subtitle: Text('${playlist.trackCount} tracks'),
            onTap: () => _addAllToPlaylist(context, playlist.id),
          ),
        ),
      ],
    );
  }

  Future<void> _addAllToPlaylist(
    BuildContext context,
    String playlistId,
  ) async {
    final PlaylistsBloc bloc = context.read<PlaylistsBloc>();
    int succeeded = 0;
    final List<String> failedTrackIds = <String>[];

    // Explicit per-item exception handling - a failure partway through
    // no longer silently aborts the rest or disappears with zero
    // feedback; every attempt is accounted for.
    for (final String trackId in trackIds) {
      try {
        bloc.add(
          PlaylistsAddTrackRequested(
            playlistId: playlistId,
            trackId: trackId,
          ),
        );
        succeeded++;
      } catch (_) {
        failedTrackIds.add(trackId);
      }
    }

    if (!context.mounted) return;
    Navigator.of(context).pop();

    final String message = failedTrackIds.isEmpty
        ? '$succeeded song${succeeded == 1 ? '' : 's'} added to playlist'
        : '$succeeded added, ${failedTrackIds.length} failed';

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

