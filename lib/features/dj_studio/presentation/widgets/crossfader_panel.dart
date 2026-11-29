import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/crossfader_curve.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';

class CrossfaderPanel extends StatelessWidget {
  const CrossfaderPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DjStudioBloc, DjStudioState>(
      buildWhen: (DjStudioState previous, DjStudioState current) =>
          previous.crossfaderPosition != current.crossfaderPosition ||
          previous.curve != current.curve,
      builder: (BuildContext context, DjStudioState state) {
        final DjStudioBloc bloc = context.read<DjStudioBloc>();

        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'CROSSFADER',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Row(
                  children: <Widget>[
                    const Text(
                      'A',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Expanded(
                      child: Slider(
                        value: state.crossfaderPosition,
                        onChanged: (double value) =>
                            bloc.add(DjCrossfaderMoved(value)),
                      ),
                    ),
                    const Text(
                      'B',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: CrossfaderCurve.values
                      .map(
                        (CrossfaderCurve curve) => ChoiceChip(
                          label: Text(_curveLabel(curve)),
                          selected: state.curve == curve,
                          onSelected: (_) =>
                              bloc.add(DjCrossfaderCurveChanged(curve)),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _curveLabel(CrossfaderCurve curve) => switch (curve) {
      CrossfaderCurve.linear => 'Linear',
      CrossfaderCurve.equalPower => 'Equal power',
      CrossfaderCurve.fullCenter => 'DJ full',
    };
