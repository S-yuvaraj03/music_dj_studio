import 'package:flutter/material.dart';

import 'meter_math.dart';

const Color _green = Color(0xFF43A047);
const Color _yellow = Color(0xFFFFB300);
const Color _red = Color(0xFFE53935);
const double _barGap = 2;

/// Two side-by-side level bars (left and right channel) - vertical, filling
/// from the bottom, or horizontal, filling from the left. Green up to
/// -12 dB, yellow up to -3 dB, red above.
class LevelMeterPainter extends CustomPainter {
  const LevelMeterPainter({
    required this.left,
    required this.right,
    required this.vertical,
    required this.trackColor,
  });

  final double left;
  final double right;
  final bool vertical;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (vertical) {
      final double barWidth = (size.width - _barGap) / 2;
      _bar(canvas, Rect.fromLTWH(0, 0, barWidth, size.height), left);
      _bar(
        canvas,
        Rect.fromLTWH(barWidth + _barGap, 0, barWidth, size.height),
        right,
      );
    } else {
      final double barHeight = (size.height - _barGap) / 2;
      _bar(canvas, Rect.fromLTWH(0, 0, size.width, barHeight), left);
      _bar(
        canvas,
        Rect.fromLTWH(0, barHeight + _barGap, size.width, barHeight),
        right,
      );
    }
  }

  void _bar(Canvas canvas, Rect rect, double level) {
    canvas.drawRect(rect, Paint()..color = trackColor);
    final double fraction = MeterMath.levelToFraction(level);
    if (fraction <= 0) return;

    void segment(double from, double to, Color color) {
      if (to <= from) return;
      final Rect part = vertical
          ? Rect.fromLTRB(
              rect.left,
              rect.bottom - to * rect.height,
              rect.right,
              rect.bottom - from * rect.height,
            )
          : Rect.fromLTRB(
              rect.left + from * rect.width,
              rect.top,
              rect.left + to * rect.width,
              rect.bottom,
            );
      canvas.drawRect(part, Paint()..color = color);
    }

    final double yellowAt = MeterMath.yellowFraction;
    final double redAt = MeterMath.redFraction;
    segment(0, fraction < yellowAt ? fraction : yellowAt, _green);
    segment(yellowAt, fraction < redAt ? fraction : redAt, _yellow);
    segment(redAt, fraction, _red);
  }

  @override
  bool shouldRepaint(LevelMeterPainter old) =>
      old.left != left ||
      old.right != right ||
      old.vertical != vertical ||
      old.trackColor != trackColor;
}
