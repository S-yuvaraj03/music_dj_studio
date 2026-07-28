import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/core/widgets/track_list_tile.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_recently_played_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_tracks_for_album_usecase.dart';
import 'package:music_dj_studio/features/player/domain/entities/repeat_mode.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_state.dart';
import 'package:music_dj_studio/features/player/presentation/player_context_x.dart';
import 'package:music_dj_studio/features/player/presentation/screens/queue_screen.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<PlayerBloc, PlayerState>(
      listenWhen: (PlayerState previous, PlayerState current) =>
          current.lastFailure != null &&
          current.lastFailure != previous.lastFailure,
      listener: (BuildContext context, PlayerState state) {
        // This is what was previously invisible - a failed playQueue()
        // used to just do nothing with zero feedback. Now it surfaces
        // here as an actual message.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Playback error: ${state.lastFailure!.message}')),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          actions: <Widget>[
            IconButton(
              icon: const Icon(Icons.bookmark_add_outlined),
              tooltip: 'Add bookmark',
              onPressed: () =>
                  context.read<PlayerBloc>().add(const PlayerBookmarkAdded()),
            ),
            IconButton(
              icon: const Icon(Icons.queue_music),
              tooltip: 'Queue',
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const QueueScreen()),
              ),
            ),
            const _SleepTimerButton(),
          ],
        ),
        body: BlocBuilder<PlayerBloc, PlayerState>(
          builder: (BuildContext context, PlayerState state) {
            final Track? track = state.queue.currentTrack;
            if (track == null) {
              return const Center(child: Text('Nothing is playing.'));
            }

            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spacingLg),
                child: Column(
                  children: <Widget>[
                    const Icon(Icons.music_note, size: 96),
                    const SizedBox(height: AppConstants.spacingMd),
                    Text(
                      track.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      '${track.artist} • ${track.album}',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                    _SeekBar(state: state),
                    _TransportControls(state: state),
                    const SizedBox(height: AppConstants.spacingSm),
                    _SecondaryControls(state: state),
                    const SizedBox(height: AppConstants.spacingLg),
                    // Day 8 revision: replaced the full flooding queue
                    // list with just a single compact "up next" preview -
                    // the full list now lives in its own Queue screen,
                    // reached via the app bar icon above.
                    _NextUpPreview(state: state),
                    const SizedBox(height: AppConstants.spacingLg),
                    _SuggestedTracks(currentTrack: track),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Shows just the single next track in the queue - not the whole list,
/// so the player screen isn't flooded. Tapping it opens the full Queue
/// screen (same destination as the app bar icon).
class _NextUpPreview extends StatelessWidget {
  const _NextUpPreview({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final int nextIndex = state.queue.currentIndex + 1;
    final bool hasNext =
        state.queue.hasNext && nextIndex < state.queue.tracks.length;
    if (!hasNext) return const SizedBox.shrink();

    final Track nextTrack = state.queue.tracks[nextIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingSm,
          ),
          child: Text('Up Next', style: Theme.of(context).textTheme.titleSmall),
        ),
        TrackListTile(
          track: nextTrack,
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const QueueScreen()),
          ),
        ),
      ],
    );
  }
}

/// Suggests tracks from the same album, falling back to recently
/// played - a modest, honest recommendation (not a full ML-driven
/// "smart recommendations" engine), reusing the same two use cases
/// Album Detail and Home already use, and the same TrackListTile
/// everywhere else in the app.
class _SuggestedTracks extends StatelessWidget {
  const _SuggestedTracks({required this.currentTrack});

  final Track currentTrack;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Track>>(
      future: _loadSuggestions(),
      builder: (BuildContext context, AsyncSnapshot<List<Track>> snapshot) {
        final List<Track> suggestions = snapshot.data ?? <Track>[];
        if (suggestions.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.spacingSm,
              ),
              child: Text(
                'Suggested for You',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            ...suggestions.map(
              (Track t) => TrackListTile(
                track: t,
                onTap: () =>
                    context.playTrackList(suggestions, suggestions.indexOf(t)),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<List<Track>> _loadSuggestions() async {
    final String? albumId = currentTrack.albumId;
    final List<Track> sameAlbum = albumId == null
        ? <Track>[]
        : (await getIt<GetTracksForAlbumUseCase>()(
              GetTracksForAlbumParams(albumId),
            ))
                .valueOrNull
                ?.where((Track t) => t.id != currentTrack.id)
                .toList() ??
            <Track>[];

    if (sameAlbum.length >= 5) return sameAlbum.take(5).toList();

    final List<Track> recentlyPlayed = (await getIt<GetRecentlyPlayedUseCase>()(
          const NoParams(),
        ))
            .valueOrNull
            ?.where((Track t) => t.id != currentTrack.id)
            .toList() ??
        <Track>[];

    return <Track>[...sameAlbum, ...recentlyPlayed].take(5).toList();
  }
}

class _SeekBar extends StatelessWidget {
  const _SeekBar({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final int durationMs = state.progress.durationMs;
    final int safeMax = durationMs == 0 ? 1 : durationMs;
    final int positionMs = state.progress.positionMs.clamp(0, safeMax);

    return Column(
      children: <Widget>[
        Slider(
          value: positionMs.toDouble(),
          max: safeMax.toDouble(),
          onChanged: (double value) => context
              .read<PlayerBloc>()
              .add(PlayerSeekRequested(value.toInt())),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingSm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(_formatMs(positionMs)),
              Text(_formatMs(durationMs)),
            ],
          ),
        ),
      ],
    );
  }

  String _formatMs(int ms) {
    final Duration d = Duration(milliseconds: ms);
    final String minutes = d.inMinutes.toString().padLeft(2, '0');
    final String seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _TransportControls extends StatelessWidget {
  const _TransportControls({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        IconButton(
          iconSize: 36,
          icon: const Icon(Icons.skip_previous),
          onPressed: () => context
              .read<PlayerBloc>()
              .add(const PlayerSkipPreviousRequested()),
        ),
        IconButton(
          iconSize: 64,
          icon: Icon(
            state.isPlaying
                ? Icons.pause_circle_filled
                : Icons.play_circle_filled,
          ),
          onPressed: () =>
              context.read<PlayerBloc>().add(const PlayerPlayPauseToggled()),
        ),
        IconButton(
          iconSize: 36,
          icon: const Icon(Icons.skip_next),
          onPressed: () =>
              context.read<PlayerBloc>().add(const PlayerSkipNextRequested()),
        ),
      ],
    );
  }
}

class _SecondaryControls extends StatelessWidget {
  const _SecondaryControls({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: <Widget>[
        IconButton(
          icon: Icon(
            Icons.shuffle,
            color: state.queue.shuffleEnabled
                ? Theme.of(context).colorScheme.primary
                : null,
          ),
          onPressed: () =>
              context.read<PlayerBloc>().add(const PlayerShuffleToggled()),
        ),
        IconButton(
          icon: Icon(_repeatIcon(state.queue.repeatMode)),
          onPressed: () =>
              context.read<PlayerBloc>().add(const PlayerRepeatModeCycled()),
        ),
        PopupMenuButton<double>(
          icon: const Icon(Icons.speed),
          onSelected: (double speed) =>
              context.read<PlayerBloc>().add(PlayerSpeedChanged(speed)),
          itemBuilder: (BuildContext context) => const <PopupMenuEntry<double>>[
            PopupMenuItem<double>(value: 0.5, child: Text('0.5x')),
            PopupMenuItem<double>(value: 0.75, child: Text('0.75x')),
            PopupMenuItem<double>(value: 1.0, child: Text('1.0x')),
            PopupMenuItem<double>(value: 1.25, child: Text('1.25x')),
            PopupMenuItem<double>(value: 1.5, child: Text('1.5x')),
            PopupMenuItem<double>(value: 2.0, child: Text('2.0x')),
          ],
        ),
      ],
    );
  }

  IconData _repeatIcon(RepeatMode mode) => switch (mode) {
        RepeatMode.off => Icons.repeat,
        RepeatMode.repeatAll => Icons.repeat_on,
        RepeatMode.repeatOne => Icons.repeat_one_on,
      };
}

class _SleepTimerButton extends StatelessWidget {
  const _SleepTimerButton();

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<Duration?>(
      icon: const Icon(Icons.bedtime_outlined),
      onSelected: (Duration? duration) =>
          context.read<PlayerBloc>().add(PlayerSleepTimerSet(duration)),
      itemBuilder: (BuildContext context) => const <PopupMenuEntry<Duration?>>[
        PopupMenuItem<Duration?>(
          value: Duration(minutes: 15),
          child: Text('15 minutes'),
        ),
        PopupMenuItem<Duration?>(
          value: Duration(minutes: 30),
          child: Text('30 minutes'),
        ),
        PopupMenuItem<Duration?>(
          value: Duration(hours: 1),
          child: Text('1 hour'),
        ),
        PopupMenuItem<Duration?>(value: null, child: Text('Cancel timer')),
      ],
    );
  }
}
