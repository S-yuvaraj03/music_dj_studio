import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/routing/app_route.dart';
import '../../../../core/routing/app_router_x.dart';
import '../../../../core/widgets/track_list_tile.dart';
import '../../domain/entities/album.dart';
import '../../domain/entities/artist.dart';
import '../../domain/entities/folder_group.dart';
import '../../domain/entities/track.dart';
import '../bloc/engagement_bloc.dart';
import '../bloc/engagement_event.dart';
import '../bloc/engagement_state.dart';
import '../bloc/library_bloc.dart';
import '../bloc/library_browse_bloc.dart';
import '../bloc/library_browse_event.dart';
import '../bloc/library_browse_state.dart';
import '../bloc/library_event.dart';
import '../bloc/library_state.dart';
import '../widgets/album_art_tile.dart';
import '../../../player/presentation/player_context_x.dart';
import '../../../playlists/presentation/widgets/add_to_playlist_sheet.dart';

/// Library tab - now with Songs/Albums/Artists/Folders tabs (Day 5),
/// building on Day 4's LibraryBloc for the Songs tab. Day 6 adds
/// EngagementBloc so Songs can show/toggle favorites inline.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<LibraryBloc>(
          create: (_) =>
              getIt<LibraryBloc>()..add(const LibraryInitializeRequested()),
        ),
        BlocProvider<LibraryBrowseBloc>(
          create: (_) =>
              getIt<LibraryBrowseBloc>()..add(const BrowseAlbumsRequested()),
        ),
        BlocProvider<EngagementBloc>(
          create: (_) =>
              getIt<EngagementBloc>()..add(const EngagementLoadRequested()),
        ),
      ],
      child: const _LibraryTabsView(),
    );
  }
}

class _LibraryTabsView extends StatefulWidget {
  const _LibraryTabsView();

  @override
  State<_LibraryTabsView> createState() => _LibraryTabsViewState();
}

class _LibraryTabsViewState extends State<_LibraryTabsView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabController;
  final bool _showFoldersTab = Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(
      length: _showFoldersTab ? 4 : 3,
      vsync: this,
    );
    _tabController.addListener(_onTabChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Catches the case where the user disabled media permission from
    // system Settings while the app was backgrounded - otherwise
    // invisible to the app until the next cold start, which is exactly
    // what made "permission missing" look like a silent bug.
    if (state == AppLifecycleState.resumed) {
      context.read<LibraryBloc>().add(const LibraryAppResumedRequested());
    }
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final LibraryBrowseBloc bloc = context.read<LibraryBrowseBloc>();
    switch (_tabController.index) {
      case 1:
        bloc.add(const BrowseAlbumsRequested());
      case 2:
        bloc.add(const BrowseArtistsRequested());
      case 3:
        bloc.add(const BrowseFoldersRequested());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => context.pushRoute(AppRoute.search),
          ),
          BlocBuilder<LibraryBrowseBloc, LibraryBrowseState>(
            buildWhen: (LibraryBrowseState p, LibraryBrowseState c) =>
                p.useGridView != c.useGridView,
            builder: (BuildContext context, LibraryBrowseState state) {
              return IconButton(
                icon: Icon(state.useGridView ? Icons.view_list : Icons.grid_view),
                tooltip: 'Toggle view',
                onPressed: () => context
                    .read<LibraryBrowseBloc>()
                    .add(const BrowseToggleViewModeRequested()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Rescan',
            onPressed: () => context
                .read<LibraryBloc>()
                .add(const LibraryRescanRequested()),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: <Widget>[
            const Tab(text: 'Songs'),
            const Tab(text: 'Albums'),
            const Tab(text: 'Artists'),
            if (_showFoldersTab) const Tab(text: 'Folders'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: <Widget>[
          const _SongsTab(),
          const _AlbumsTab(),
          const _ArtistsTab(),
          if (_showFoldersTab) const _FoldersTab(),
        ],
      ),
    );
  }
}

class _SongsTab extends StatelessWidget {
  const _SongsTab();

  @override
  Widget build(BuildContext context) {
    return BlocListener<LibraryBloc, LibraryState>(
      listenWhen: (LibraryState previous, LibraryState current) =>
          current is LibraryPermissionDenied && current.isPermanentlyDenied,
      listener: (BuildContext context, LibraryState state) {
        _showPermanentlyDeniedDialog(context);
      },
      child: BlocBuilder<LibraryBloc, LibraryState>(
        builder: (BuildContext context, LibraryState state) {
          return switch (state) {
            LibraryInitial() =>
              const Center(child: CircularProgressIndicator()),
            LibraryPermissionDenied(:final isPermanentlyDenied) =>
              _PermissionDeniedView(isPermanentlyDenied: isPermanentlyDenied),
            LibraryScanning(:final tracks) =>
              _TrackList(tracks: tracks, showLoading: true),
            LibraryLoaded(:final tracks) =>
              _TrackList(tracks: tracks, showLoading: false),
            LibraryFailureState(:final failure) =>
              Center(child: Text(failure.message)),
          };
        },
      ),
    );
  }

  void _showPermanentlyDeniedDialog(BuildContext context) {
    final LibraryBloc bloc = context.read<LibraryBloc>();
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Media access disabled'),
          content: const Text(
            'Music access was turned off for this app. Enable it in '
            'Settings to see your library.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                bloc.add(const LibraryOpenSettingsRequested());
              },
              child: const Text('Open Settings'),
            ),
          ],
        );
      },
    );
  }
}

class _PermissionDeniedView extends StatelessWidget {
  const _PermissionDeniedView({required this.isPermanentlyDenied});

  final bool isPermanentlyDenied;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.music_off, size: 48),
            const SizedBox(height: AppConstants.spacingMd),
            Text(
              isPermanentlyDenied
                  ? 'Media access was disabled. Open Settings to enable it.'
                  : 'Media access is needed to find music on this device.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppConstants.spacingMd),
            FilledButton(
              onPressed: () => context.read<LibraryBloc>().add(
                    isPermanentlyDenied
                        ? const LibraryOpenSettingsRequested()
                        : const LibraryInitializeRequested(),
                  ),
              child: Text(isPermanentlyDenied ? 'Open Settings' : 'Grant Access'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackList extends StatefulWidget {
  const _TrackList({required this.tracks, required this.showLoading});

  final List<Track> tracks;
  final bool showLoading;

  @override
  State<_TrackList> createState() => _TrackListState();
}

class _TrackListState extends State<_TrackList> {
  final Set<String> _selectedIds = <String>{};

  bool get _isSelecting => _selectedIds.isNotEmpty;

  void _toggleSelection(String trackId) {
    setState(() {
      if (!_selectedIds.remove(trackId)) {
        _selectedIds.add(trackId);
      }
    });
  }

  void _clearSelection() => setState(_selectedIds.clear);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        if (widget.showLoading) const LinearProgressIndicator(),
        if (_isSelecting) _SelectionToolbar(
          selectedCount: _selectedIds.length,
          onCancel: _clearSelection,
          onAddToFavorites: () => _bulkAddToFavorites(context),
          onAddToPlaylist: () => _bulkAddToPlaylist(context),
        ),
        Expanded(
          child: widget.tracks.isEmpty
              ? const Center(child: Text('No music found on this device.'))
              : BlocBuilder<EngagementBloc, EngagementState>(
                  buildWhen: (EngagementState p, EngagementState c) =>
                      p.favoriteTrackIds != c.favoriteTrackIds,
                  builder: (BuildContext context, EngagementState state) {
                    return ListView.builder(
                      itemCount: widget.tracks.length,
                      itemBuilder: (BuildContext context, int index) {
                        final Track track = widget.tracks[index];
                        final bool isFavorite =
                            state.favoriteTrackIds.contains(track.id);
                        final bool isSelected =
                            _selectedIds.contains(track.id);

                        return TrackListTile(
                          track: track,
                          selected: isSelected,
                          leadingOverride: _isSelecting
                              ? Checkbox(
                                  value: isSelected,
                                  onChanged: (_) =>
                                      _toggleSelection(track.id),
                                )
                              : null,
                          onTap: _isSelecting
                              ? () => _toggleSelection(track.id)
                              : () => context.playTrackList(
                                    widget.tracks,
                                    index,
                                  ),
                          // Long-press enters multi-select mode - same
                          // gesture convention already used for rename
                          // actions elsewhere in Library.
                          onLongPress: () => _toggleSelection(track.id),
                          trailing: _isSelecting
                              ? null
                              : IconButton(
                                  icon: Icon(
                                    isFavorite
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    color:
                                        isFavorite ? Colors.redAccent : null,
                                  ),
                                  onPressed: () => context
                                      .read<EngagementBloc>()
                                      .add(
                                        EngagementToggleFavoriteRequested(
                                          track.id,
                                        ),
                                      ),
                                ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// Bulk-favorites the selection. Deliberately only toggles tracks that
  /// are NOT already favorited - EngagementToggleFavoriteRequested is a
  /// toggle, not a "set favorited," so blindly looping it over a
  /// selection that mixes favorited and non-favorited tracks would
  /// un-favorite the ones already favorited. This is exactly the kind
  /// of bug proper exception/edge-case handling is meant to catch.
  void _bulkAddToFavorites(BuildContext context) {
    final EngagementBloc bloc = context.read<EngagementBloc>();
    final Set<String> alreadyFavorited = bloc.state.favoriteTrackIds;
    int added = 0;

    for (final String trackId in _selectedIds) {
      try {
        if (!alreadyFavorited.contains(trackId)) {
          bloc.add(EngagementToggleFavoriteRequested(trackId));
          added++;
        }
      } catch (_) {
        // Individual failures don't abort the rest of the loop - each
        // track is independent.
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added == 0
              ? 'Selected songs were already in Favorites'
              : '$added song${added == 1 ? '' : 's'} added to Favorites',
        ),
      ),
    );
    _clearSelection();
  }

  Future<void> _bulkAddToPlaylist(BuildContext context) async {
    final List<String> ids = _selectedIds.toList();
    _clearSelection();
    await showAddToPlaylistSheet(context, trackIds: ids);
  }
}

class _SelectionToolbar extends StatelessWidget {
  const _SelectionToolbar({
    required this.selectedCount,
    required this.onCancel,
    required this.onAddToFavorites,
    required this.onAddToPlaylist,
  });

  final int selectedCount;
  final VoidCallback onCancel;
  final VoidCallback onAddToFavorites;
  final VoidCallback onAddToPlaylist;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingSm,
          vertical: AppConstants.spacingXs,
        ),
        child: Row(
          children: <Widget>[
            IconButton(icon: const Icon(Icons.close), onPressed: onCancel),
            Expanded(child: Text('$selectedCount selected')),
            IconButton(
              icon: const Icon(Icons.favorite_border),
              tooltip: 'Add to Favorites',
              onPressed: onAddToFavorites,
            ),
            IconButton(
              icon: const Icon(Icons.playlist_add),
              tooltip: 'Add to Playlist',
              onPressed: onAddToPlaylist,
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumsTab extends StatelessWidget {
  const _AlbumsTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryBrowseBloc, LibraryBrowseState>(
      builder: (BuildContext context, LibraryBrowseState state) {
        if (state.isLoading && state.albums.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.albums.isEmpty) {
          return const Center(child: Text('No albums found.'));
        }

        return state.useGridView
            ? _AlbumsGrid(albums: state.albums)
            : _AlbumsReorderableList(albums: state.albums);
      },
    );
  }
}

class _AlbumsGrid extends StatelessWidget {
  const _AlbumsGrid({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppConstants.spacingMd,
        crossAxisSpacing: AppConstants.spacingMd,
        childAspectRatio: 1,
      ),
      itemCount: albums.length,
      itemBuilder: (BuildContext context, int index) {
        final Album album = albums[index];
        return GestureDetector(
          // Day 8: tap now opens Album Detail (previously albums had no
          // way to be "opened" at all - only renamed via long-press).
          onTap: () => context.pushRoute(AppRoute.albumDetail, extra: album),
          onLongPress: () => _showRenameDialog(context, album),
          child: AlbumArtTile(album: album),
        );
      },
    );
  }
}

class _AlbumsReorderableList extends StatelessWidget {
  const _AlbumsReorderableList({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      itemCount: albums.length,
      itemBuilder: (BuildContext context, int index) {
        final Album album = albums[index];
        return ListTile(
          key: ValueKey<String>(album.albumId),
          leading: const Icon(Icons.album),
          title: Text(album.displayName),
          subtitle: Text('${album.artistName} • ${album.trackCount} tracks'),
          // Day 8: tap opens Album Detail. Rename stays an explicit
          // icon button (not tap or long-press) so it never competes
          // with either "open album" or drag-to-reorder.
          onTap: () =>
              context.pushRoute(AppRoute.albumDetail, extra: album),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Rename',
                onPressed: () => _showRenameDialog(context, album),
              ),
              // Drag now only starts from this handle, via
              // ReorderableDragStartListener - the rest of the ListTile
              // (including the rename button) is free of drag gesture
              // competition entirely.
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
        );
      },
      onReorder: (int oldIndex, int newIndex) {
        final List<Album> reordered = List<Album>.of(albums);
        final Album moved = reordered.removeAt(oldIndex);
        final int insertIndex = newIndex > oldIndex ? newIndex - 1 : newIndex;
        reordered.insert(insertIndex, moved);

        context.read<LibraryBrowseBloc>().add(
              BrowseReorderAlbumsRequested(
                reordered.map((Album a) => a.albumId).toList(),
              ),
            );
      },
    );
  }
}

void _showRenameDialog(BuildContext context, Album album) {
  final TextEditingController controller = TextEditingController(
    text: album.displayName,
  );
  final LibraryBrowseBloc bloc = context.read<LibraryBrowseBloc>();

  showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Rename album'),
        content: TextField(controller: controller, autofocus: true),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              bloc.add(
                BrowseRenameAlbumRequested(
                  albumId: album.albumId,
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

class _ArtistsTab extends StatelessWidget {
  const _ArtistsTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryBrowseBloc, LibraryBrowseState>(
      builder: (BuildContext context, LibraryBrowseState state) {
        if (state.isLoading && state.artists.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.artists.isEmpty) {
          return const Center(child: Text('No artists found.'));
        }

        return ListView.builder(
          itemCount: state.artists.length,
          itemBuilder: (BuildContext context, int index) {
            final Artist artist = state.artists[index];
            return ListTile(
              leading: const Icon(Icons.person),
              title: Text(artist.name),
              subtitle: Text(
                '${artist.albumCount} albums • ${artist.trackCount} tracks',
              ),
              onTap: () =>
                  context.pushRoute(AppRoute.artistDetail, extra: artist),
            );
          },
        );
      },
    );
  }
}

class _FoldersTab extends StatelessWidget {
  const _FoldersTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryBrowseBloc, LibraryBrowseState>(
      builder: (BuildContext context, LibraryBrowseState state) {
        if (state.isLoading && state.folders.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.folders.isEmpty) {
          return const Center(child: Text('No folders found.'));
        }

        return ListView.builder(
          itemCount: state.folders.length,
          itemBuilder: (BuildContext context, int index) {
            final FolderGroup folder = state.folders[index];
            return ListTile(
              leading: const Icon(Icons.folder),
              title: Text(folder.folderPath),
              subtitle: Text('${folder.trackCount} tracks'),
            );
          },
        );
      },
    );
  }
}
