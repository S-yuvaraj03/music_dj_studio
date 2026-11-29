import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../library/domain/entities/track.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/dj_limits.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';
import 'deck_seek_bar.dart';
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

        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            // Safety net on small phones: scrolls instead of overflowing.
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _DeckHeader(deck: deck, track: view.track),
                  const SizedBox(height: 8),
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
                    DeckSeekBar(
                      position: view.position,
                      duration: view.duration,
                      onSeek: (Duration target) => bloc.add(
                        DjSeekRequested(deck: deck, position: target),
                      ),
                    ),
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
  const _DeckHeader({required this.deck, required this.track});

  final DeckId deck;
  final Track? track;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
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
            track!.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall,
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
