import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../domain/entities/dj_limits.dart';
import '../../domain/entities/waveform_data.dart';
import 'waveform_geometry.dart';

/// Draws a deck's waveform: peak (light) and rms (solid) per pixel column,
/// the loop region, hot-cue markers, the beat grid (zoomed view only) and
/// the playhead.
///
/// Overview: the whole track fits the width and the playhead moves.
/// Zoomed: a window of [DjLimits.waveformWindowSeconds] scrolls past a
/// fixed playhead in the middle.
class WaveformPainter extends CustomPainter {
  WaveformPainter({
    required this.wave,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.zoomed,
    required this.peakColor,
    required this.bodyColor,
    required this.playheadColor,
    required this.beatColor,
    required this.loopColor,
    required this.cueColors,
    required this.cueSeconds,
    this.loopStartSeconds,
    this.loopEndSeconds,
    this.beatPeriodSeconds,
    this.firstBeatSeconds = 0,
  });

  final WaveformData? wave;
  final double positionSeconds;
  final double durationSeconds;
  final bool zoomed;
  final Color peakColor;
  final Color bodyColor;
  final Color playheadColor;
  final Color beatColor;
  final Color loopColor;
  final List<Color> cueColors;
  final List<double?> cueSeconds;
  final double? loopStartSeconds;
  final double? loopEndSeconds;
  final double? beatPeriodSeconds;
  final double firstBeatSeconds;

  @override
  void paint(Canvas canvas, Size size) {
    final int width = size.width.floor();
    if (width <= 0 || size.height <= 0) return;
    final double mid = size.height / 2;
    final double windowSeconds = DjLimits.waveformWindowSeconds;
    final double windowStart = positionSeconds - windowSeconds / 2;

    // Time (seconds) -> x pixel, for the current view.
    double xOf(double seconds) {
      if (zoomed) return (seconds - windowStart) / windowSeconds * size.width;
      return durationSeconds > 0 ? seconds / durationSeconds * size.width : 0;
    }

    double clampX(double x) => x < 0 ? 0 : (x > size.width ? size.width : x);

    // 1. The loop region, behind everything else.
    final double? loopStart = loopStartSeconds;
    final double? loopEnd = loopEndSeconds;
    if (loopStart != null && loopEnd != null) {
      final double left = clampX(xOf(loopStart));
      final double right = clampX(xOf(loopEnd));
      if (right > left) {
        canvas.drawRect(
          Rect.fromLTRB(left, 0, right, size.height),
          Paint()..color = loopColor,
        );
      }
    }

    // 2. The waveform: one vertical line per pixel column.
    final WaveformData? data = wave;
    if (data != null && data.bucketCount > 0 && data.maxPeak > 0) {
      final double scale = (size.height / 2 - 1) / data.maxPeak;
      final Paint peakPaint = Paint()
        ..color = peakColor
        ..strokeWidth = 1;
      final Paint bodyPaint = Paint()
        ..color = bodyColor
        ..strokeWidth = 1;
      for (int x = 0; x < width; ++x) {
        final ({int start, int end})? range = zoomed
            ? WaveformGeometry.zoomedRange(
                x,
                width,
                windowStart,
                windowSeconds,
                data.bucketsPerSecond,
                data.bucketCount,
              )
            : WaveformGeometry.overviewRange(x, width, data.bucketCount);
        if (range == null) continue;
        double peak = 0;
        double rms = 0;
        for (int i = range.start; i < range.end; ++i) {
          peak = math.max(peak, data.peakAt(i));
          rms = math.max(rms, data.rmsAt(i));
        }
        final double px = x + 0.5;
        canvas.drawLine(
          Offset(px, mid - peak * scale),
          Offset(px, mid + peak * scale),
          peakPaint,
        );
        canvas.drawLine(
          Offset(px, mid - rms * scale),
          Offset(px, mid + rms * scale),
          bodyPaint,
        );
      }
    }

    // 3. The beat grid (zoomed view only - in the overview it would be a smear).
    final double? period = beatPeriodSeconds;
    if (zoomed && period != null && period > 0) {
      final Paint beatPaint = Paint()
        ..color = beatColor
        ..strokeWidth = 1;
      for (final double t in WaveformGeometry.beatTimes(
        firstBeatSeconds,
        period,
        windowStart,
        windowStart + windowSeconds,
      )) {
        final double x = xOf(t);
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), beatPaint);
      }
    }

    // 4. Hot-cue markers.
    for (int i = 0; i < cueSeconds.length && i < cueColors.length; ++i) {
      final double? t = cueSeconds[i];
      if (t == null) continue;
      final double x = xOf(t);
      if (x < 0 || x > size.width) continue;
      final Paint cuePaint = Paint()
        ..color = cueColors[i]
        ..strokeWidth = 2;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), cuePaint);
      canvas.drawCircle(Offset(x, 4), 3, cuePaint);
    }

    // 5. The playhead.
    final double playheadX = zoomed ? size.width / 2 : clampX(xOf(positionSeconds));
    canvas.drawLine(
      Offset(playheadX, 0),
      Offset(playheadX, size.height),
      Paint()
        ..color = playheadColor
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(WaveformPainter old) {
    return old.positionSeconds != positionSeconds ||
        old.durationSeconds != durationSeconds ||
        old.zoomed != zoomed ||
        !identical(old.wave, wave) ||
        old.loopStartSeconds != loopStartSeconds ||
        old.loopEndSeconds != loopEndSeconds ||
        old.beatPeriodSeconds != beatPeriodSeconds ||
        old.firstBeatSeconds != firstBeatSeconds ||
        !listEquals(old.cueSeconds, cueSeconds);
  }
}
