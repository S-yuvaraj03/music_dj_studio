import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../domain/entities/playlist.dart';
import '../bloc/playlists_bloc.dart';
import '../bloc/playlists_event.dart';
import '../bloc/playlists_state.dart';
import 'playlist_detail_screen.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PlaylistsBloc>(
      create: (_) =>
          getIt<PlaylistsBloc>()..add(const PlaylistsLoadRequested()),
      child: const _PlaylistsView(),
    );
  }
}

class _PlaylistsView extends StatelessWidget {
  const _PlaylistsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Playlists')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateDialog(context),
        child: const Icon(Icons.add),
      ),
      body: BlocBuilder<PlaylistsBloc, PlaylistsState>(
        builder: (BuildContext context, PlaylistsState state) {
          return switch (state) {
            PlaylistsInitial() =>
              const Center(child: CircularProgressIndicator()),
            PlaylistsFailureState(:final failure) =>
              Center(child: Text(failure.message)),
            PlaylistsLoaded(:final playlists) when playlists.isEmpty =>
              const Center(
                child: Text('No playlists yet. Tap + to create one.'),
              ),
            PlaylistsLoaded(:final playlists) =>
              _PlaylistReorderableList(playlists: playlists),
          };
        },
      ),
    );
  }

  void _showCreateDialog(BuildContext context) {
    final TextEditingController controller = TextEditingController();
    final PlaylistsBloc bloc = context.read<PlaylistsBloc>();

    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('New playlist'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Playlist name'),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final String name = controller.text.trim();
                if (name.isNotEmpty) {
                  bloc.add(PlaylistsCreateRequested(name));
                }
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }
}

class _PlaylistReorderableList extends StatelessWidget {
  const _PlaylistReorderableList({required this.playlists});

  final List<Playlist> playlists;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      itemCount: playlists.length,
      itemBuilder: (BuildContext context, int index) {
        final Playlist playlist = playlists[index];
        return Dismissible(
          key: ValueKey<String>(playlist.id),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Theme.of(context).colorScheme.errorContainer,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.spacingLg,
            ),
            child: const Icon(Icons.delete_outline),
          ),
          confirmDismiss: (_) => _confirmDelete(context, playlist),
          onDismissed: (_) => context
              .read<PlaylistsBloc>()
              .add(PlaylistsDeleteRequested(playlist.id)),
          child: ListTile(
            leading: const Icon(Icons.queue_music),
            title: Text(playlist.name),
            subtitle: Text('${playlist.trackCount} tracks'),
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => PlaylistDetailScreen(playlist: playlist),
              ),
            ),
            onLongPress: () => _showRenameDialog(context, playlist),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  icon: Icon(
                    playlist.isFavorite
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: playlist.isFavorite ? Colors.redAccent : null,
                  ),
                  onPressed: () => context
                      .read<PlaylistsBloc>()
                      .add(PlaylistsToggleFavoriteRequested(playlist.id)),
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
            ),
          ),
        );
      },
      onReorder: (int oldIndex, int newIndex) {
        final List<Playlist> reordered = List<Playlist>.of(playlists);
        final Playlist moved = reordered.removeAt(oldIndex);
        final int insertIndex = newIndex > oldIndex ? newIndex - 1 : newIndex;
        reordered.insert(insertIndex, moved);

        context.read<PlaylistsBloc>().add(
              PlaylistsReorderRequested(
                reordered.map((Playlist p) => p.id).toList(),
              ),
            );
      },
    );
  }

  Future<bool> _confirmDelete(BuildContext context, Playlist playlist) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete playlist?'),
          content: Text(
            '"${playlist.name}" will be deleted. Your songs are not '
            'affected.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  void _showRenameDialog(BuildContext context, Playlist playlist) {
    final TextEditingController controller = TextEditingController(
      text: playlist.name,
    );
    final PlaylistsBloc bloc = context.read<PlaylistsBloc>();

    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Rename playlist'),
          content: TextField(controller: controller, autofocus: true),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                bloc.add(
                  PlaylistsRenameRequested(
                    playlistId: playlist.id,
                    newName: controller.text.trim(),
                  ),
                );
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }
}
