import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/deck_id.dart';
import '../../domain/entities/eq_band.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';

const double _labelWidth = 40;
const double _killWidth = 44;
const int _eqSliderSteps = 40; // 0.5 (flat) lands exactly on a step
const int _filterSliderSteps = 40; // 0 (off) lands exactly on a step

/// A deck's EQ (low / mid / high, each with a kill switch) and its sweep
/// filter. Tap a label to put that knob back to the middle.
class DeckFxPanel extends StatelessWidget {
  const DeckFxPanel({required this.deck, required this.view, super.key});

  final DeckId deck;
  final DjDeckViewState view;

  @override
  Widget build(BuildContext context) {
    final DjStudioBloc bloc = context.read<DjStudioBloc>();

    return Column(
      children: <Widget>[
        for (final EqBand band in EqBand.values)
          _FxRow(
            label: _bandLabel(band),
            value: view.eq.position(band),
            min: 0,
            max: 1,
            steps: _eqSliderSteps,
            resetValue: 0.5,
            onChanged: (double value) => bloc.add(
              DjEqChanged(deck: deck, band: band, position: value),
            ),
            trailing: _KillButton(
              killed: view.eq.isKilled(band),
              onPressed: () => bloc.add(DjEqKillToggled(deck: deck, band: band)),
            ),
          ),
        _FxRow(
          label: 'FILTER',
          value: view.filter,
          min: -1,
          max: 1,
          steps: _filterSliderSteps,
          resetValue: 0,
          onChanged: (double value) =>
              bloc.add(DjFilterChanged(deck: deck, value: value)),
        ),
      ],
    );
  }
}

class _FxRow extends StatelessWidget {
  const _FxRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.steps,
    required this.resetValue,
    required this.onChanged,
    this.trailing,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int steps;
  final double resetValue;
  final ValueChanged<double> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
          width: _labelWidth,
          child: InkWell(
            onTap: () => onChanged(resetValue),
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Text(label, style: Theme.of(context).textTheme.labelSmall),
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: steps,
            onChanged: onChanged,
          ),
        ),
        SizedBox(width: _killWidth, child: trailing),
      ],
    );
  }
}

class _KillButton extends StatelessWidget {
  const _KillButton({required this.killed, required this.onPressed});

  final bool killed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: const Text('KILL'),
      selected: killed,
      onSelected: (_) => onPressed(),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      labelPadding: const EdgeInsets.symmetric(horizontal: 1),
      labelStyle: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
    );
  }
}

String _bandLabel(EqBand band) => switch (band) {
      EqBand.low => 'LOW',
      EqBand.mid => 'MID',
      EqBand.high => 'HIGH',
    };
