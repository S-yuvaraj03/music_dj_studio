import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/deck_id.dart';
import '../../domain/entities/hot_cues.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';
import 'waveform_painter.dart';

const double _waveformHeight = 48;
const List<Color> _cueColors = <Color>[
  Colors.redAccent,
  Colors.orangeAccent,
  Colors.greenAccent,
  Colors.lightBlueAccent,
];

/// One deck's waveform with a time label.
///
/// Overview (default): the whole track; tap or drag to seek (the seek is sent
/// when the finger lifts, like the slider this replaces). Zoomed: a scrolling
/// window with the beat grid - view only. While zoomed and playing, the
/// playhead is advanced between the engine's position updates so the scroll
/// is smooth instead of stepping every 50 ms.
class DeckWaveform extends StatefulWidget {
  const DeckWaveform({required this.deck, required this.view, super.key});

  final DeckId deck;
  final DjDeckViewState view;

  @override
  State<DeckWaveform> createState() => _DeckWaveformState();
}

class _DeckWaveformState extends State<DeckWaveform>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  // For smooth scrolling: the last position the engine reported, and the
  // ticker time at which it arrived.
  Duration _elapsed = Duration.zero;
  Duration _anchorElapsed = Duration.zero;
  Duration _anchorPosition = Duration.zero;

  // Fraction of the track under the finger while dragging (overview).
  double? _dragFraction;

  @override
  void initState() {
    super.initState();
    _anchorPosition = widget.view.position;
    _ticker = createTicker((Duration elapsed) {
      setState(() => _elapsed = elapsed);
    });
    _syncTicker();
  }

  @override
  void didUpdateWidget(DeckWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view.position != oldWidget.view.position) {
      _anchorPosition = widget.view.position;
      _anchorElapsed = _elapsed;
    }
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _syncTicker() {
    final bool needed = widget.view.waveformZoomed && widget.view.isPlaying;
    if (needed && !_ticker.isActive) {
      // A restarted ticker counts from zero again.
      _elapsed = Duration.zero;
      _anchorElapsed = Duration.zero;
      _anchorPosition = widget.view.position;
      _ticker.start();
    } else if (!needed && _ticker.isActive) {
      _ticker.stop();
    }
  }

  double get _durationSeconds => widget.view.duration.inMicroseconds / 1000000.0;

  /// Where the playhead is drawn, in seconds.
  double get _shownSeconds {
    final DjDeckViewState view = widget.view;
    final double? drag = _dragFraction;
    if (drag != null) return drag * _durationSeconds;
    if (!(view.waveformZoomed && view.isPlaying)) {
      return view.position.inMicroseconds / 1000000.0;
    }
    final double sinceUpdate =
        (_elapsed - _anchorElapsed).inMicroseconds / 1000000.0;
    final double direction = view.isReversed ? -1 : 1;
    final double t = _anchorPosition.inMicroseconds / 1000000.0 +
        sinceUpdate * view.rate * direction;
    final double length = _durationSeconds;
    return t < 0 ? 0 : (t > length ? length : t);
  }

  void _seekToFraction(double fraction) {
    final double f = fraction < 0 ? 0 : (fraction > 1 ? 1 : fraction);
    context.read<DjStudioBloc>().add(
          DjSeekRequested(
            deck: widget.deck,
            position: Duration(
              microseconds: (f * widget.view.duration.inMicroseconds).round(),
            ),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final DjDeckViewState view = widget.view;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final double shown = _shownSeconds;
    final bool zoomed = view.waveformZoomed;
    final bool canSeek = !zoomed && view.duration > Duration.zero;
    final double? bpm = view.bpm;
    final Duration? loopStart = view.loopStart;
    final Duration? loopLength = view.loopLength;
    final bool showLoop = view.isLooping && loopStart != null && loopLength != null;

    return Column(
      children: <Widget>[
        SizedBox(
          height: _waveformHeight,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              return Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: canSeek
                          ? (TapUpDetails d) =>
                              _seekToFraction(d.localPosition.dx / width)
                          : null,
                      onHorizontalDragUpdate: canSeek
                          ? (DragUpdateDetails d) => setState(
                                () => _dragFraction = (d.localPosition.dx / width)
                                    .clamp(0.0, 1.0),
                              )
                          : null,
                      onHorizontalDragEnd: canSeek
                          ? (DragEndDetails d) {
                              final double? fraction = _dragFraction;
                              setState(() => _dragFraction = null);
                              if (fraction != null) _seekToFraction(fraction);
                            }
                          : null,
                      child: CustomPaint(
                        painter: WaveformPainter(
                          wave: view.analysis?.waveform,
                          positionSeconds: shown,
                          durationSeconds: _durationSeconds,
                          zoomed: zoomed,
                          peakColor: colors.onSurface.withAlpha(70),
                          bodyColor: colors.primary,
                          playheadColor: colors.tertiary,
                          beatColor: colors.onSurface.withAlpha(60),
                          loopColor: colors.secondary.withAlpha(70),
                          cueColors: _cueColors,
                          cueSeconds: <double?>[
                            for (int i = 0; i < HotCues.slotCount; ++i)
                              view.cues[i] == null
                                  ? null
                                  : view.cues[i]!.inMicroseconds / 1000000.0,
                          ],
                          loopStartSeconds: showLoop
                              ? loopStart.inMicroseconds / 1000000.0
                              : null,
                          loopEndSeconds: showLoop
                              ? (loopStart + loopLength).inMicroseconds /
                                  1000000.0
                              : null,
                          beatPeriodSeconds: bpm == null ? null : 60.0 / bpm,
                          firstBeatSeconds: (view.analysis?.firstBeat ??
                                      Duration.zero)
                                  .inMicroseconds /
                              1000000.0,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: InkResponse(
                      onTap: () => context
                          .read<DjStudioBloc>()
                          .add(DjWaveformZoomToggled(widget.deck)),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          zoomed ? Icons.zoom_out : Icons.zoom_in,
                          size: 16,
                          color: colors.onSurface.withAlpha(180),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Text(
          '${_formatTime(shown)} / ${_formatTime(_durationSeconds)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

String _formatTime(double seconds) {
  final int whole = seconds.floor();
  final String minutes = (whole ~/ 60).toString();
  final String rest = (whole % 60).toString().padLeft(2, '0');
  return '$minutes:$rest';
}
