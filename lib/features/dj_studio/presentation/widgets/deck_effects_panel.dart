import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/deck_effect.dart';
import '../../domain/entities/deck_id.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';

const TextStyle _chipText = TextStyle(fontSize: 11);
const EdgeInsets _chipPadding = EdgeInsets.symmetric(horizontal: 2);
const double _labelWidth = 56;

/// A deck's send effect: pick echo, reverb or flanger, choose its one
/// setting (echo length in beats, room size or sweep speed), how much of it
/// to hear, and switch it on. Switching it off lets the echoes and the
/// reverb ring out.
class DeckEffectsPanel extends StatelessWidget {
  const DeckEffectsPanel({required this.deck, required this.view, super.key});

  final DeckId deck;
  final DjDeckViewState view;

  void _change(BuildContext context, DeckEffectSettings settings) {
    context
        .read<DjStudioBloc>()
        .add(DjEffectChanged(deck: deck, settings: settings));
  }

  @override
  Widget build(BuildContext context) {
    final DeckEffectSettings fx = view.effect;
    final TextStyle? small = Theme.of(context).textTheme.labelSmall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            for (final DeckEffectType type in DeckEffectType.values)
              ChoiceChip(
                label: Text(type.label),
                labelStyle: _chipText,
                labelPadding: _chipPadding,
                visualDensity: VisualDensity.compact,
                selected: fx.type == type,
                onSelected: (_) => _change(context, fx.copyWith(type: type)),
              ),
            FilterChip(
              label: Text(fx.enabled ? 'ON' : 'OFF'),
              labelStyle: _chipText,
              labelPadding: _chipPadding,
              visualDensity: VisualDensity.compact,
              showCheckmark: false,
              selected: fx.enabled,
              onSelected: (bool on) =>
                  _change(context, fx.copyWith(enabled: on)),
            ),
          ],
        ),
        Row(
          children: <Widget>[
            SizedBox(
              width: _labelWidth,
              child: Text(_settingLabel(fx.type), style: small),
            ),
            Expanded(
              child: Wrap(
                spacing: 6,
                children: <Widget>[
                  if (fx.type == DeckEffectType.echo)
                    for (final EchoBeats b in EchoBeats.values)
                      _settingChip(
                        context,
                        b.label,
                        fx.echoBeats == b,
                        () => _change(context, fx.copyWith(echoBeats: b)),
                      ),
                  if (fx.type == DeckEffectType.reverb)
                    for (final RoomSize r in RoomSize.values)
                      _settingChip(
                        context,
                        r.label,
                        fx.room == r,
                        () => _change(context, fx.copyWith(room: r)),
                      ),
                  if (fx.type == DeckEffectType.flanger)
                    for (final FlangerSpeed s in FlangerSpeed.values)
                      _settingChip(
                        context,
                        s.label,
                        fx.flangerSpeed == s,
                        () => _change(context, fx.copyWith(flangerSpeed: s)),
                      ),
                ],
              ),
            ),
          ],
        ),
        Row(
          children: <Widget>[
            SizedBox(width: _labelWidth, child: Text('AMOUNT', style: small)),
            Expanded(
              child: Slider(
                value: fx.amount,
                onChanged: (double value) =>
                    _change(context, fx.copyWith(amount: value)),
              ),
            ),
          ],
        ),
        if (fx.type == DeckEffectType.echo && view.bpm == null)
          Text(
            'Tempo unknown: the echo is timed to ${DeckEffectSettings.assumedBpm.round()} BPM.',
            style: small,
          ),
      ],
    );
  }

  static String _settingLabel(DeckEffectType type) => switch (type) {
        DeckEffectType.echo => 'BEATS',
        DeckEffectType.reverb => 'ROOM',
        DeckEffectType.flanger => 'SPEED',
      };

  Widget _settingChip(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return ChoiceChip(
      label: Text(label),
      labelStyle: _chipText,
      labelPadding: _chipPadding,
      visualDensity: VisualDensity.compact,
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}
