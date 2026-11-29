import 'package:flutter/material.dart';

/// Seek slider + "1:23 / 3:45" label for one deck.
///
/// While the user drags, the slider shows the drag position (that is
/// purely visual, transient state - it belongs here, not in the bloc);
/// the seek itself is sent once, when the drag ends.
class DeckSeekBar extends StatefulWidget {
  const DeckSeekBar({
    required this.position,
    required this.duration,
    required this.onSeek,
    super.key,
  });

  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;

  @override
  State<DeckSeekBar> createState() => _DeckSeekBarState();
}

class _DeckSeekBarState extends State<DeckSeekBar> {
  Duration? _dragPosition;

  @override
  Widget build(BuildContext context) {
    final Duration shown = _dragPosition ?? widget.position;
    final int maxMs = widget.duration.inMilliseconds;

    return Column(
      children: <Widget>[
        Slider(
          value: shown.inMilliseconds.clamp(0, maxMs) / 1000.0,
          max: maxMs > 0 ? maxMs / 1000.0 : 1.0,
          onChanged: maxMs > 0
              ? (double seconds) => setState(
                    () => _dragPosition =
                        Duration(milliseconds: (seconds * 1000).round()),
                  )
              : null,
          onChangeEnd: (double seconds) {
            final Duration target =
                Duration(milliseconds: (seconds * 1000).round());
            setState(() => _dragPosition = null);
            widget.onSeek(target);
          },
        ),
        Text(
          '${_formatTime(shown)} / ${_formatTime(widget.duration)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

String _formatTime(Duration d) {
  final int totalSeconds = d.inSeconds;
  final String minutes = (totalSeconds ~/ 60).toString();
  final String seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
