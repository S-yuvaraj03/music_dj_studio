import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/widgets/track_list_tile.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/domain/entities/repeat_mode.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_state.dart';
import 'package:music_dj_studio/features/player/presentation/player_context_x.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: 'Add bookmark',
            onPressed: () =>
                context.read<PlayerBloc>().add(const PlayerBookmarkAdded()),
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

          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppConstants.spacingLg,
                  AppConstants.spacingLg,
                  AppConstants.spacingLg,
                  0,
                ),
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
                  ],
                ),
              ),
              const Divider(height: AppConstants.spacingLg),
              Expanded(child: _UpNextList(state: state)),
            ],
          );
        },
      ),
    );
  }
}

class _UpNextList extends StatelessWidget {
  const _UpNextList({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final List<Track> tracks = state.queue.tracks;
    final int currentIndex = state.queue.currentIndex;

    if (tracks.isEmpty) return const SizedBox.shrink();

    return ListView.builder(
      itemCount: tracks.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.spacingMd,
              vertical: AppConstants.spacingSm,
            ),
            child: Text(
              'Up Next',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          );
        }
        final int trackIndex = index - 1;
        // Reusing the same TrackListTile every other list in the app
        // uses - tapping jumps playback straight to this queue index.
        return TrackListTile(
          track: tracks[trackIndex],
          isPlaying: trackIndex == currentIndex,
          onTap: () => context.playTrackList(tracks, trackIndex),
        );
      },
    );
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
