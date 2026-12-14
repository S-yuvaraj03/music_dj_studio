import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/deck_id.dart';
import '../../domain/entities/hot_cues.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';
import 'deck_seek_bar.dart';

const List<double> _loopBeats = <double>[0.5, 1, 2, 4, 8];

/// Hot cues and beat loops for one deck. The seek bar is repeated here so a
/// cue can be placed by scrubbing to a spot.
///
/// Cue pads fire on finger-DOWN (a DJ pad that waits for the finger to lift
/// feels late). To delete a cue, switch on CLR and tap it.
class DeckCuePanel extends StatelessWidget {
  const DeckCuePanel({required this.deck, required this.view, super.key});

  final DeckId deck;
  final DjDeckViewState view;

  @override
  Widget build(BuildContext context) {
    final DjStudioBloc bloc = context.read<DjStudioBloc>();

    return Column(
      children: <Widget>[
        DeckSeekBar(
          position: view.position,
          duration: view.duration,
          onSeek: (Duration target) =>
              bloc.add(DjSeekRequested(deck: deck, position: target)),
        ),
        Row(
          children: <Widget>[
            for (int slot = 0; slot < HotCues.slotCount; ++slot)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _CuePad(
                    slot: slot,
                    time: view.cues[slot],
                    clearing: view.cueClearMode,
                    onDown: () =>
                        bloc.add(DjCuePressed(deck: deck, slot: slot)),
                  ),
                ),
              ),
            FilterChip(
              label: const Text('CLR'),
              labelStyle: const TextStyle(fontSize: 11),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              labelPadding: const EdgeInsets.symmetric(horizontal: 2),
              showCheckmark: false,
              selected: view.cueClearMode,
              onSelected: (_) => bloc.add(DjCueClearModeToggled(deck)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          children: <Widget>[
            for (final double beats in _loopBeats)
              FilterChip(
                label: Text(_loopLabel(beats)),
                labelStyle: const TextStyle(fontSize: 12),
                visualDensity: VisualDensity.compact,
                labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                showCheckmark: false,
                selected: view.isLooping && view.loopBeats == beats,
                // Beat loops need a tempo; without one they stay disabled.
                onSelected: view.bpm == null
                    ? null
                    : (_) => bloc.add(DjLoopRequested(deck: deck, beats: beats)),
              ),
            ActionChip(
              label: const Text('OUT'),
              labelStyle: const TextStyle(fontSize: 12),
              visualDensity: VisualDensity.compact,
              labelPadding: const EdgeInsets.symmetric(horizontal: 2),
              onPressed:
                  view.isLooping ? () => bloc.add(DjLoopExited(deck)) : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _CuePad extends StatelessWidget {
  const _CuePad({
    required this.slot,
    required this.time,
    required this.clearing,
    required this.onDown,
  });

  final int slot;
  final Duration? time;
  final bool clearing;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool isSet = time != null;

    return Listener(
      onPointerDown: (_) => onDown(),
      child: SizedBox(
        height: 36,
        child: FilledButton(
          // The Listener above does the work; this is for the press animation.
          onPressed: () {},
          style: FilledButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            backgroundColor: !isSet
                ? colors.surfaceContainerHighest
                : (clearing ? colors.errorContainer : colors.primary),
            foregroundColor: !isSet
                ? colors.onSurfaceVariant
                : (clearing ? colors.onErrorContainer : colors.onPrimary),
          ),
          child: FittedBox(
            child: Text(
              time == null ? '${slot + 1}' : _cueLabel(time!),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}

String _loopLabel(double beats) => beats < 1 ? '1/2' : beats.toStringAsFixed(0);

String _cueLabel(Duration d) {
  final int seconds = d.inSeconds;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}
