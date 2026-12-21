import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/deck_id.dart';
import '../../domain/entities/dj_levels.dart';
import '../bloc/dj_meters_cubit.dart';
import 'level_meter_painter.dart';

const double _deckMeterWidth = 14;

/// A deck's stereo level meter: a thin vertical pair of bars beside its
/// panel. Shows what the deck contributes to the mix (after EQ, volume and
/// the crossfader).
class DeckMeter extends StatelessWidget {
  const DeckMeter({required this.deck, super.key});

  final DeckId deck;

  @override
  Widget build(BuildContext context) {
    final Color track = Theme.of(context).colorScheme.surfaceContainerHighest;

    return BlocBuilder<DjMetersCubit, DjLevels>(
      buildWhen: (DjLevels previous, DjLevels current) =>
          previous.deck(deck) != current.deck(deck),
      builder: (BuildContext context, DjLevels levels) {
        final StereoLevel level = levels.deck(deck);
        return SizedBox(
          width: _deckMeterWidth,
          child: CustomPaint(
            painter: LevelMeterPainter(
              left: level.left,
              right: level.right,
              vertical: true,
              trackColor: track,
            ),
          ),
        );
      },
    );
  }
}
