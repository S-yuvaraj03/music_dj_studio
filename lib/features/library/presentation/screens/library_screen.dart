import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_state.dart';

/// Library tab - real content replacing Day 2's placeholder. Zero
/// business logic: this widget only dispatches events and renders
/// whatever [LibraryBloc] emits.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LibraryBloc>(
      create: (_) =>
          getIt<LibraryBloc>()..add(const LibraryInitializeRequested()),
      child: const _LibraryView(),
    );
  }
}

class _LibraryView extends StatelessWidget {
  const _LibraryView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Rescan',
            onPressed: () => context
                .read<LibraryBloc>()
                .add(const LibraryRescanRequested()),
          ),
        ],
      ),
      body: BlocBuilder<LibraryBloc, LibraryState>(
        builder: (BuildContext context, LibraryState state) {
          return switch (state) {
            LibraryInitial() => const Center(
                child: CircularProgressIndicator(),
              ),
            LibraryPermissionDenied() => const _PermissionDeniedView(),
            LibraryScanning(:final tracks) => _TrackListView(
                tracks: tracks,
                showScanningIndicator: true,
              ),
            LibraryLoaded(:final tracks) => _TrackListView(
                tracks: tracks,
                showScanningIndicator: false,
              ),
            LibraryFailureState(:final failure) => Center(
                child: Text(failure.message),
              ),
          };
        },
      ),
    );
  }
}

class _PermissionDeniedView extends StatelessWidget {
  const _PermissionDeniedView();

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
            const Text(
              'Media access is needed to find music on this device.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppConstants.spacingMd),
            FilledButton(
              onPressed: () => context
                  .read<LibraryBloc>()
                  .add(const LibraryInitializeRequested()),
              child: const Text('Grant Access'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackListView extends StatelessWidget {
  const _TrackListView({
    required this.tracks,
    required this.showScanningIndicator,
  });

  final List<Track> tracks;
  final bool showScanningIndicator;

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty && !showScanningIndicator) {
      return const Center(child: Text('No music found on this device.'));
    }

    return Column(
      children: <Widget>[
        if (showScanningIndicator) const LinearProgressIndicator(),
        Expanded(
          child: ListView.builder(
            itemCount: tracks.length,
            itemBuilder: (BuildContext context, int index) {
              final Track track = tracks[index];
              return ListTile(
                leading: const Icon(Icons.music_note),
                title: Text(track.title, maxLines: 1),
                subtitle: Text(
                  '${track.artist} • ${track.album}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
