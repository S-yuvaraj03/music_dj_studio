import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../dj_studio/presentation/widgets/track_picker_dialog.dart';
import '../../../library/domain/entities/track.dart';
import '../../domain/entities/mix_estimate.dart';
import '../../domain/entities/mix_limits.dart';
import '../../domain/entities/mix_progress.dart';
import '../../domain/entities/mix_song.dart';
import '../../domain/entities/mix_transition_style.dart';
import '../bloc/mix_creator_bloc.dart';
import '../bloc/mix_creator_event.dart';
import '../bloc/mix_creator_state.dart';

/// Pick 2 to 5 songs, choose how they are joined, and the app makes one
/// continuous mix and saves it to the phone's Music folder.
class MixCreatorScreen extends StatelessWidget {
  const MixCreatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<MixCreatorBloc>(
      create: (_) => getIt<MixCreatorBloc>()..add(const MixCreatorStarted()),
      child: const _MixCreatorView(),
    );
  }
}

class _MixCreatorView extends StatelessWidget {
  const _MixCreatorView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MixCreatorBloc, MixCreatorState>(
      builder: (BuildContext context, MixCreatorState state) {
        return PopScope(
          // While a mix is being made the way out is the Cancel button.
          canPop: state.phase != MixPhase.working,
          child: Scaffold(
            appBar: AppBar(title: const Text('Mix Creator')),
            body: switch (state.phase) {
              MixPhase.editing => _EditorBody(state: state),
              MixPhase.working => _WorkingBody(state: state),
              MixPhase.done => _DoneBody(state: state),
              MixPhase.failed => _FailedBody(state: state),
            },
          ),
        );
      },
    );
  }
}

String _formatDuration(Duration duration) {
  final int total = duration.inSeconds;
  final String seconds = (total % 60).toString().padLeft(2, '0');
  return '${total ~/ 60}:$seconds';
}

String _formatMegabytes(int bytes) {
  final int digits = bytes < 100000000 ? 1 : 0;
  return '${(bytes / 1000000).toStringAsFixed(digits)} MB';
}

class _EditorBody extends StatelessWidget {
  const _EditorBody({required this.state});

  final MixCreatorState state;

  Future<void> _addSong(BuildContext context) async {
    final MixCreatorBloc bloc = context.read<MixCreatorBloc>();
    final List<Track> choices = state.availableTracks
        .where((Track t) => !state.songs.any((MixSong s) => s.track.id == t.id))
        .toList();
    final Track? picked = await showTrackPickerDialog(context, choices);
    if (picked != null) bloc.add(MixSongAdded(picked));
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final MixCreatorBloc bloc = context.read<MixCreatorBloc>();
    final List<MixSong> songs = state.songs;
    final double length = state.settings.transitionSeconds;

    return ListView(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      children: <Widget>[
        Text(
          'Songs (${songs.length} of ${MixLimits.maxSongs})',
          style: text.titleMedium,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        if (songs.isEmpty)
          Text(
            'Add ${MixLimits.minSongs} to ${MixLimits.maxSongs} songs. They '
            'play in this order, each mixed into the next.',
          )
        else
          for (int i = 0; i < songs.length; i++)
            _SongRow(
              index: i,
              song: songs[i],
              isFirst: i == 0,
              isLast: i == songs.length - 1,
            ),
        const SizedBox(height: AppConstants.spacingSm),
        OutlinedButton.icon(
          onPressed: state.canAddSong ? () => _addSong(context) : null,
          icon: const Icon(Icons.add),
          label: const Text('Add song'),
        ),
        const Divider(height: AppConstants.spacingXl),
        Text('How to join them', style: text.titleMedium),
        const SizedBox(height: AppConstants.spacingSm),
        SegmentedButton<MixTransitionStyle>(
          showSelectedIcon: false,
          segments: MixTransitionStyle.values
              .map(
                (MixTransitionStyle s) => ButtonSegment<MixTransitionStyle>(
                  value: s,
                  label: Text(s.label, textAlign: TextAlign.center),
                ),
              )
              .toList(),
          selected: <MixTransitionStyle>{state.settings.style},
          onSelectionChanged: (Set<MixTransitionStyle> chosen) =>
              bloc.add(MixStyleChanged(chosen.first)),
        ),
        const SizedBox(height: AppConstants.spacingSm),
        Text(state.settings.style.description),
        const SizedBox(height: AppConstants.spacingMd),
        Text(
          'Transition length: ${length.round()} seconds',
          style: text.titleSmall,
        ),
        Slider(
          value: length,
          min: MixLimits.minTransitionSeconds,
          max: MixLimits.maxTransitionSeconds,
          divisions: (MixLimits.maxTransitionSeconds -
                  MixLimits.minTransitionSeconds)
              .round(),
          label: '${length.round()} s',
          onChanged: (double value) => bloc.add(MixLengthChanged(value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Match tempo and beats'),
          subtitle: const Text(
            'Speeds the next song up or down a little (at most 12%) and '
            'starts it on a beat, so the two songs\' beats line up. Skipped '
            'where the tempos are too different or could not be measured.',
          ),
          value: state.settings.beatMatch,
          onChanged: (bool value) =>
              bloc.add(MixBeatMatchChanged(enabled: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Level the volume'),
          subtitle: const Text(
            'Brings every song to about the same loudness (the level '
            'streaming services use), so a quiet song does not follow a '
            'loud one.',
          ),
          value: state.settings.normalizeLoudness,
          onChanged: (bool value) =>
              bloc.add(MixNormalizeChanged(enabled: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Cut silence at the ends'),
          subtitle: const Text(
            'Removes silent intros and endings from songs you have not '
            'trimmed yourself.',
          ),
          value: state.settings.autoTrim,
          onChanged: (bool value) =>
              bloc.add(MixAutoTrimChanged(enabled: value)),
        ),
        const SizedBox(height: AppConstants.spacingMd),
        if (songs.length >= MixLimits.minSongs) ...<Widget>[
          _EstimateText(songs: songs, state: state),
          const SizedBox(height: AppConstants.spacingSm),
        ],
        FilledButton.icon(
          onPressed: state.canCreate
              ? () => bloc.add(const MixCreatePressed())
              : null,
          icon: const Icon(Icons.graphic_eq),
          label: const Text('Create mix'),
        ),
        const SizedBox(height: AppConstants.spacingSm),
        Text(
          'Making a mix can take a minute or two. The result is saved as a '
          'WAV file in your Music folder.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}

class _EstimateText extends StatelessWidget {
  const _EstimateText({required this.songs, required this.state});

  final List<MixSong> songs;
  final MixCreatorState state;

  @override
  Widget build(BuildContext context) {
    final MixEstimate estimate = MixEstimate.of(songs, state.settings);
    return Text(
      'Roughly ${_formatDuration(estimate.duration)} long, about '
      '${_formatMegabytes(estimate.fileBytes)} as a WAV file.',
      style: Theme.of(context).textTheme.bodyMedium,
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.index,
    required this.song,
    required this.isFirst,
    required this.isLast,
  });

  final int index;
  final MixSong song;
  final bool isFirst;
  final bool isLast;

  Future<void> _editTrim(BuildContext context) async {
    final MixCreatorBloc bloc = context.read<MixCreatorBloc>();
    final _TrimChoice? choice = await showModalBottomSheet<_TrimChoice>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => _TrimSheet(song: song),
    );
    if (choice == null) return;
    if (choice.useWholeSong) {
      bloc.add(MixSongTrimCleared(index));
    } else {
      bloc.add(MixSongTrimmed(index, start: choice.start, end: choice.end));
    }
  }

  @override
  Widget build(BuildContext context) {
    final MixCreatorBloc bloc = context.read<MixCreatorBloc>();
    final bool canTrim = song.durationSeconds >= 2 * MixLimits.minPartSeconds;
    return Card(
      margin: const EdgeInsets.only(bottom: AppConstants.spacingSm),
      child: Column(
        children: <Widget>[
          ListTile(
            leading: CircleAvatar(child: Text('${index + 1}')),
            title: Text(
              song.track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  song.track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (song.hasTrim)
                  Text(
                    'Plays ${_formatDuration(Duration(seconds: song.startSeconds.round()))}'
                    ' – ${_formatDuration(Duration(seconds: song.endSeconds.round()))}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  tooltip: 'Move up',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_upward),
                  onPressed:
                      isFirst ? null : () => bloc.add(MixSongMovedUp(index)),
                ),
                IconButton(
                  tooltip: 'Move down',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_downward),
                  onPressed:
                      isLast ? null : () => bloc.add(MixSongMovedDown(index)),
                ),
                IconButton(
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close),
                  onPressed: () => bloc.add(MixSongRemoved(index)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: AppConstants.spacingSm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                children: <Widget>[
                  TextButton.icon(
                    onPressed: canTrim ? () => _editTrim(context) : null,
                    icon: const Icon(Icons.content_cut, size: 18),
                    label: Text(song.hasTrim ? 'Change trim' : 'Trim'),
                  ),
                  if (song.hasTrim)
                    TextButton(
                      onPressed: () => bloc.add(MixSongTrimCleared(index)),
                      child: const Text('Use whole song'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the trim sheet hands back: a new part, or "use the whole song".
class _TrimChoice {
  const _TrimChoice({required this.start, required this.end})
      : useWholeSong = false;

  const _TrimChoice.wholeSong()
      : start = 0,
        end = 0,
        useWholeSong = true;

  final double start;
  final double end;
  final bool useWholeSong;
}

class _TrimSheet extends StatefulWidget {
  const _TrimSheet({required this.song});

  final MixSong song;

  @override
  State<_TrimSheet> createState() => _TrimSheetState();
}

class _TrimSheetState extends State<_TrimSheet> {
  late RangeValues _values;

  @override
  void initState() {
    super.initState();
    final double length = widget.song.durationSeconds;
    _values = RangeValues(
      widget.song.startSeconds.clamp(0.0, length),
      widget.song.endSeconds.clamp(0.0, length),
    );
  }

  String _at(double seconds) =>
      _formatDuration(Duration(seconds: seconds.round()));

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final double length = widget.song.durationSeconds;
    final double played = _values.end - _values.start;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppConstants.spacingMd,
          AppConstants.spacingMd,
          AppConstants.spacingMd,
          AppConstants.spacingMd + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Trim', style: text.titleLarge),
            Text(
              widget.song.track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppConstants.spacingMd),
            RangeSlider(
              values: _values,
              max: length,
              divisions: length.round(),
              labels: RangeLabels(_at(_values.start), _at(_values.end)),
              onChanged: (RangeValues values) {
                // Keep a usable part: the handles stop at the minimum gap.
                if (values.end - values.start < MixLimits.minPartSeconds) {
                  return;
                }
                setState(() => _values = values);
              },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Start  ${_at(_values.start)}'),
                Text('End  ${_at(_values.end)}'),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              'Plays ${_at(played)} of ${_at(length)}. A song you cut is '
              'faded in or out where it needs it.',
              style: text.bodySmall,
            ),
            const SizedBox(height: AppConstants.spacingMd),
            Row(
              children: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context)
                      .pop(const _TrimChoice.wholeSong()),
                  child: const Text('Use whole song'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(
                    _TrimChoice(start: _values.start, end: _values.end),
                  ),
                  child: const Text('Apply'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkingBody extends StatelessWidget {
  const _WorkingBody({required this.state});

  final MixCreatorState state;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final MixProgress? progress = state.progress;
    final double fraction = (progress?.fraction ?? 0).clamp(0.0, 1.0);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Making your mix', style: text.titleLarge),
            const SizedBox(height: AppConstants.spacingLg),
            LinearProgressIndicator(value: fraction),
            const SizedBox(height: AppConstants.spacingMd),
            Text(progress?.detail ?? ''),
            Text('${(fraction * 100).round()}%'),
            const SizedBox(height: AppConstants.spacingLg),
            OutlinedButton(
              onPressed: () =>
                  context.read<MixCreatorBloc>().add(const MixCancelPressed()),
              child: const Text('Cancel'),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            Text(
              'Keep the app open until the mix is ready.',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _DoneBody extends StatelessWidget {
  const _DoneBody({required this.state});

  final MixCreatorState state;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final MixResult? result = state.result;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.check_circle,
              size: 72,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: AppConstants.spacingMd),
            Text('Your mix is ready', style: text.titleLarge),
            if (result != null) ...<Widget>[
              const SizedBox(height: AppConstants.spacingSm),
              Text(result.displayName, textAlign: TextAlign.center),
              Text(
                '${_formatDuration(Duration(seconds: result.durationSeconds.round()))}'
                ' · ${_formatMegabytes(result.sizeBytes)}',
              ),
            ],
            const SizedBox(height: AppConstants.spacingMd),
            Text(
              'Saved in Music/Music DJ Studio. Play it in any music app; it '
              'also shows up in your Library once the Library refreshes.',
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
            const SizedBox(height: AppConstants.spacingLg),
            FilledButton(
              onPressed: () => context
                  .read<MixCreatorBloc>()
                  .add(const MixReturnedToEditing()),
              child: const Text('Make another'),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FailedBody extends StatelessWidget {
  const _FailedBody({required this.state});

  final MixCreatorState state;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.error_outline,
              size: 72,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: AppConstants.spacingMd),
            Text('The mix could not be made', style: text.titleLarge),
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              state.message ?? 'Something went wrong.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppConstants.spacingLg),
            FilledButton(
              onPressed: () => context
                  .read<MixCreatorBloc>()
                  .add(const MixReturnedToEditing()),
              child: const Text('Back'),
            ),
          ],
        ),
      ),
    );
  }
}
