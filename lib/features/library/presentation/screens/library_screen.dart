import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/routing/app_route.dart';
import 'package:music_dj_studio/core/routing/app_router_x.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';
import 'package:music_dj_studio/features/library/domain/entities/artist.dart';
import 'package:music_dj_studio/features/library/domain/entities/folder_group.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/engagement_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/engagement_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/engagement_state.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_browse_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_browse_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_browse_state.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_state.dart';
import 'package:music_dj_studio/features/library/presentation/widgets/album_art_tile.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';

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

class _TrackList extends StatelessWidget {
  const _TrackList({required this.tracks, required this.showLoading});

  final List<Track> tracks;
  final bool showLoading;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        if (showLoading) const LinearProgressIndicator(),
        Expanded(
          child: tracks.isEmpty
              ? const Center(child: Text('No music found on this device.'))
              : BlocBuilder<EngagementBloc, EngagementState>(
                  buildWhen: (EngagementState p, EngagementState c) =>
                      p.favoriteTrackIds != c.favoriteTrackIds,
                  builder: (BuildContext context, EngagementState state) {
                    return ListView.builder(
                      itemCount: tracks.length,
                      itemBuilder: (BuildContext context, int index) {
                        final Track track = tracks[index];
                        final bool isFavorite =
                            state.favoriteTrackIds.contains(track.id);

                        return ListTile(
                          leading: const Icon(Icons.music_note),
                          title: Text(track.title, maxLines: 1),
                          subtitle: Text(
                            '${track.artist} • ${track.album}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          // Day 7: tapping now starts real playback with
                          // this list as the queue, at the tapped index.
                          // Play-count/Recently-Played recording is now
                          // automatic (PlayerBloc records a play the
                          // moment a new track becomes current) - the
                          // manual EngagementTrackTappedForPlayback
                          // simulate-trigger from Day 6 is no longer
                          // needed here.
                          onTap: () => context.read<PlayerBloc>().add(
                                PlayerQueueRequested(
                                  tracks: tracks,
                                  startIndex: index,
                                ),
                              ),
                          trailing: IconButton(
                            icon: Icon(
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: isFavorite ? Colors.redAccent : null,
                            ),
                            onPressed: () => context
                                .read<EngagementBloc>()
                                .add(
                                  EngagementToggleFavoriteRequested(track.id),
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
          // Rename is now an explicit tap target - no longer competing
          // with drag-to-reorder, which was the cause of a single touch
          // triggering rename instead of a drag.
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
