import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/sfx_pad.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';

const int _padColumns = 4;
const double _padSpacing = 6;
const double _padAspectRatio = 1.25;

/// A grid of one-shot sound-effect pads with a volume slider and a stop
/// button. Pads fire on the finger-DOWN, not on release: a DJ pad that
/// waits for the finger to lift feels late.
class SfxPanel extends StatelessWidget {
  const SfxPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DjStudioBloc, DjStudioState>(
      buildWhen: (DjStudioState previous, DjStudioState current) =>
          previous.isSfxReady != current.isSfxReady ||
          previous.sfxVolume != current.sfxVolume,
      builder: (BuildContext context, DjStudioState state) {
        final DjStudioBloc bloc = context.read<DjStudioBloc>();

        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('SFX', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                GridView.count(
                  crossAxisCount: _padColumns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: _padSpacing,
                  crossAxisSpacing: _padSpacing,
                  childAspectRatio: _padAspectRatio,
                  children: <Widget>[
                    for (final SfxPad pad in SfxPad.values)
                      _PadButton(pad: pad, enabled: state.isSfxReady),
                  ],
                ),
                Row(
                  children: <Widget>[
                    const Icon(Icons.volume_up, size: 18),
                    Expanded(
                      child: Slider(
                        value: state.sfxVolume,
                        onChanged: (double value) =>
                            bloc.add(DjSfxVolumeChanged(value)),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Stop effects',
                      onPressed: state.isSfxReady
                          ? () => bloc.add(const DjSfxStopRequested())
                          : null,
                      icon: const Icon(Icons.stop_circle_outlined, size: 22),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton({required this.pad, required this.enabled});

  final SfxPad pad;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final DjStudioBloc bloc = context.read<DjStudioBloc>();

    return Listener(
      onPointerDown: enabled ? (_) => bloc.add(DjSfxPadPressed(pad)) : null,
      child: FilledButton.tonal(
        // The Listener above does the work; this is for the press animation.
        onPressed: enabled ? () {} : null,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
        ),
        child: FittedBox(
          child: Text(
            _padLabel(pad),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

String _padLabel(SfxPad pad) => switch (pad) {
      SfxPad.airhorn => 'HORN',
      SfxPad.airhornTriple => 'HORN3',
      SfxPad.siren => 'SIREN',
      SfxPad.laser => 'LASER',
      SfxPad.riser => 'RISER',
      SfxPad.boom => 'BOOM',
      SfxPad.fall => 'FALL',
      SfxPad.clap => 'CLAP',
    };
