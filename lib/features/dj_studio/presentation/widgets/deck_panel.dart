import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../library/domain/entities/track.dart';
import '../../../library/presentation/widgets/track_art.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/deck_page.dart';
import '../../domain/entities/dj_limits.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';
import 'deck_cue_panel.dart';
import 'deck_effects_panel.dart';
import 'deck_fx_panel.dart';
import 'deck_waveform.dart';
import 'track_picker_dialog.dart';

/// One deck: track info, load button, transport, seek, volume and speed.
/// Pure rendering - every action is an event to [DjStudioBloc].
class DeckPanel extends StatelessWidget {
  const DeckPanel({required this.deck, super.key});

  final DeckId deck;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DjStudioBloc, DjStudioState>(
      buildWhen: (DjStudioState previous, DjStudioState current) =>
          previous.deck(deck) != current.deck(deck),
      builder: (BuildContext context, DjStudioState state) {
        final DjDeckViewState view = state.deck(deck);
        final DjStudioBloc bloc = context.read<DjStudioBloc>();

        return Theme(
          data: Theme.of(context).copyWith(
            sliderTheme: Theme.of(context).sliderTheme.copyWith(
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 14),
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 8),
                ),
          ),
          child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            // Safety net on small phones: scrolls instead of overflowing.
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _DeckHeader(deck: deck, view: view),
                  const SizedBox(height: 8),
                  if (view.hasTrack) ...<Widget>[
                    _TempoRow(
                      deck: deck,
                      view: view,
                      canSync: view.bpm != null &&
                          state.deck(_otherDeck(deck)).playingBpm != null,
                    ),
                    const SizedBox(height: 4),
                  ],
                  Row(
                    children: <Widget>[
                      FilledButton.tonalIcon(
                        onPressed:
                            view.isLoading ? null : () => _pickTrack(context),
                        icon: const Icon(Icons.library_music),
                        label: const Text('Load'),
                      ),
                      const SizedBox(width: 8),
                      if (view.hasTrack)
                        IconButton.filled(
                          onPressed: view.isLoading
                              ? null
                              : () => bloc.add(DjPlayPauseToggled(deck)),
                          icon: Icon(
                            view.isPlaying ? Icons.pause : Icons.play_arrow,
                          ),
                        ),
                      if (view.isLoading) ...<Widget>[
                        const SizedBox(width: 12),
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ],
                    ],
                  ),
                  if (view.hasTrack) ...<Widget>[
                    _PerformanceRow(deck: deck, view: view),
                    if (view.page == DeckPage.eq)
                      DeckFxPanel(deck: deck, view: view)
                    else if (view.page == DeckPage.cues)
                      DeckCuePanel(deck: deck, view: view)
                    else if (view.page == DeckPage.effects)
                      DeckEffectsPanel(deck: deck, view: view)
                    else ...<Widget>[
                    DeckWaveform(deck: deck, view: view),
                    Row(
                      children: <Widget>[
                        const Icon(Icons.volume_down, size: 18),
                        Expanded(
                          child: Slider(
                            value: view.channelGain,
                            onChanged: (double value) => bloc.add(
                              DjDeckGainChanged(deck: deck, gain: value),
                            ),
                          ),
                        ),
                        const Icon(Icons.volume_up, size: 18),
                      ],
                    ),
                    Row(
                      children: <Widget>[
                        const Icon(Icons.speed, size: 18),
                        Expanded(
                          child: Slider(
                            value: view.rate,
                            min: DjLimits.minRate,
                            max: DjLimits.maxRate,
                            divisions: DjLimits.rateSliderDivisions,
                            onChanged: (double value) => bloc.add(
                              DjDeckRateChanged(deck: deck, rate: value),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 56,
                          child: Text(
                            _rateLabel(view.rate),
                            textAlign: TextAlign.end,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Normal speed',
                          onPressed: view.rate == 1.0
                              ? null
                              : () => bloc.add(
                                    DjDeckRateChanged(deck: deck, rate: 1.0),
                                  ),
                          icon: const Icon(Icons.restart_alt, size: 20),
                        ),
                      ],
                    ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
        );
      },
    );
  }

  Future<void> _pickTrack(BuildContext context) async {
    final DjStudioBloc bloc = context.read<DjStudioBloc>();
    final Track? picked =
        await showTrackPickerDialog(context, bloc.state.availableTracks);
    if (picked == null) return;
    bloc.add(DjTrackLoadRequested(deck: deck, track: picked));
  }
}

class _DeckHeader extends StatelessWidget {
  const _DeckHeader({required this.deck, required this.view});

  final DeckId deck;
  final DjDeckViewState view;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Track? track = view.track;
    return Row(
      children: <Widget>[
        if (track != null)
          TrackArt(
            albumArtUri: track.albumArtUri,
            trackId: track.id,
            size: 44,
          )
        else
          Icon(Icons.album_outlined, size: 44, color: text.bodySmall?.color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(_deckLabel(deck), style: text.labelLarge),
              Text(
                track?.title ?? 'No track loaded',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
              if (track != null)
                Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
            ],
          ),
        ),
        if (track != null)
          IconButton(
            tooltip: 'Eject',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.eject),
            onPressed: view.isLoading
                ? null
                : () => context.read<DjStudioBloc>().add(DjDeckEjected(deck)),
          ),
      ],
    );
  }
}

String _deckLabel(DeckId deck) => switch (deck) {
      DeckId.a => 'DECK A',
      DeckId.b => 'DECK B',
    };

String _rateLabel(double rate) {
  final double percent = (rate - 1.0) * 100;
  final String sign = percent >= 0 ? '+' : '';
  return '$sign${percent.toStringAsFixed(1)}%';
}

/// Detected tempo, with x2 / /2 octave correction and a one-shot SYNC to the
/// other deck. A "~" in front means the detector was not confident.
class _TempoRow extends StatelessWidget {
  const _TempoRow({
    required this.deck,
    required this.view,
    required this.canSync,
  });

  final DeckId deck;
  final DjDeckViewState view;
  final bool canSync;

  @override
  Widget build(BuildContext context) {
    final DjStudioBloc bloc = context.read<DjStudioBloc>();

    return Row(
      children: <Widget>[
        Text(
          _bpmLabel(view),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const Spacer(),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Half tempo',
          onPressed: view.bpm == null || view.bpmOctave <= -1
              ? null
              : () => bloc.add(DjBpmOctaveShifted(deck: deck, shift: -1)),
          icon: const Text('/2'),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Double tempo',
          onPressed: view.bpm == null || view.bpmOctave >= 1
              ? null
              : () => bloc.add(DjBpmOctaveShifted(deck: deck, shift: 1)),
          icon: const Text('x2'),
        ),
        TextButton(
          onPressed: canSync ? () => bloc.add(DjSyncRequested(deck)) : null,
          child: const Text('SYNC'),
        ),
      ],
    );
  }
}

// Below this detector confidence the tempo is shown as a guess ("~").
const double _confidentBpm = 0.6;

DeckId _otherDeck(DeckId deck) => deck == DeckId.a ? DeckId.b : DeckId.a;

String _bpmLabel(DjDeckViewState view) {
  final double? playing = view.playingBpm;
  if (playing == null) return 'BPM  --';
  final bool unsure = (view.analysis?.confidence ?? 0) < _confidentBpm;
  final String prefix = unsure ? '~' : '';
  return 'BPM  $prefix${playing.toStringAsFixed(1)}';
}

/// Performance controls (reverse, brake, backspin) and the switches between
/// the deck's pages: transport, EQ / filter, cues / loops.
class _PerformanceRow extends StatelessWidget {
  const _PerformanceRow({required this.deck, required this.view});

  final DeckId deck;
  final DjDeckViewState view;

  @override
  Widget build(BuildContext context) {
    final DjStudioBloc bloc = context.read<DjStudioBloc>();
    const TextStyle chipText = TextStyle(fontSize: 11);
    const EdgeInsets chipLabelPadding = EdgeInsets.symmetric(horizontal: 2);

    return Wrap(
      spacing: 6,
      children: <Widget>[
        FilterChip(
          label: const Text('REV'),
          labelStyle: chipText,
          labelPadding: chipLabelPadding,
          visualDensity: VisualDensity.compact,
          showCheckmark: false,
          selected: view.isReversed,
          onSelected: (_) => bloc.add(DjReverseToggled(deck)),
        ),
        ActionChip(
          label: const Text('BRAKE'),
          labelStyle: chipText,
          labelPadding: chipLabelPadding,
          visualDensity: VisualDensity.compact,
          onPressed:
              view.isPlaying ? () => bloc.add(DjBrakeRequested(deck)) : null,
        ),
        ActionChip(
          label: const Text('SPIN'),
          tooltip: 'Backspin',
          labelStyle: chipText,
          labelPadding: chipLabelPadding,
          visualDensity: VisualDensity.compact,
          onPressed:
              view.isPlaying ? () => bloc.add(DjBackspinRequested(deck)) : null,
        ),
        FilterChip(
          label: const Text('EQ'),
          labelStyle: chipText,
          labelPadding: chipLabelPadding,
          visualDensity: VisualDensity.compact,
          showCheckmark: false,
          selected: view.page == DeckPage.eq,
          onSelected: (_) => bloc.add(
            DjDeckPageSelected(deck: deck, page: DeckPage.eq),
          ),
        ),
        FilterChip(
          label: const Text('CUE'),
          labelStyle: chipText,
          labelPadding: chipLabelPadding,
          visualDensity: VisualDensity.compact,
          showCheckmark: false,
          selected: view.page == DeckPage.cues,
          onSelected: (_) => bloc.add(
            DjDeckPageSelected(deck: deck, page: DeckPage.cues),
          ),
        ),
        FilterChip(
          label: const Text('FX'),
          labelStyle: chipText,
          labelPadding: chipLabelPadding,
          visualDensity: VisualDensity.compact,
          showCheckmark: false,
          // Lit while the deck's effect is sounding, so it can be seen from
          // the other pages too.
          selected: view.page == DeckPage.effects || view.effect.enabled,
          onSelected: (_) => bloc.add(
            DjDeckPageSelected(deck: deck, page: DeckPage.effects),
          ),
        ),
        FilterChip(
          label: const Text('QNT'),
          labelStyle: chipText,
          labelPadding: chipLabelPadding,
          visualDensity: VisualDensity.compact,
          showCheckmark: false,
          selected: view.quantize,
          // Needs the song's beats: without a tempo there is nothing to snap to.
          onSelected: view.beatGrid == null
              ? null
              : (_) => bloc.add(DjQuantizeToggled(deck: deck)),
        ),
      ],
    );
  }
}
