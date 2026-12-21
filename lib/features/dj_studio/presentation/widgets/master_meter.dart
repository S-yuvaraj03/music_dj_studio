import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/dj_levels.dart';
import '../bloc/dj_meters_cubit.dart';
import 'level_meter_painter.dart';

const double _masterMeterHeight = 16;
const double _clipLampSize = 10;

/// The master level: a horizontal pair of bars over the mixer, with a lamp
/// that lights when the mix goes past full scale (clipping).
class MasterMeter extends StatelessWidget {
  const MasterMeter({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return BlocBuilder<DjMetersCubit, DjLevels>(
      buildWhen: (DjLevels previous, DjLevels current) =>
          previous.master != current.master ||
          previous.isClipping != current.isClipping,
      builder: (BuildContext context, DjLevels levels) {
        return Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: _masterMeterHeight,
                child: CustomPaint(
                  painter: LevelMeterPainter(
                    left: levels.master.left,
                    right: levels.master.right,
                    vertical: false,
                    trackColor: colors.surfaceContainerHighest,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: 'Clip',
              child: Container(
                width: _clipLampSize,
                height: _clipLampSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: levels.isClipping
                      ? const Color(0xFFE53935)
                      : colors.surfaceContainerHighest,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
