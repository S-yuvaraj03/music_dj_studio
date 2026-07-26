import 'package:flutter/material.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

/// The single reusable row for displaying a track in any list -
/// Library's Songs tab, Search results, Album detail, and the Player
/// screen's "Up Next" section all use this same widget instead of each
/// hand-rolling their own `ListTile`.
///
/// Pure presentation: it renders a [Track] and reports taps via
/// [onTap]/[onLongPress] - it has no idea what tapping *means* (playing
/// a queue, opening a detail screen, etc). That decision belongs to
/// whoever places this widget, keeping this component reusable across
/// completely different contexts without modification (Open/Closed).
class TrackListTile extends StatelessWidget {
  const TrackListTile({
    required this.track,
    this.onTap,
    this.onLongPress,
    this.trailing,
    this.isPlaying = false,
    super.key,
  });

  final Track track;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;

  /// Highlights the row when this track is the one currently playing -
  /// purely visual, driven by whatever state the caller already has.
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ListTile(
      leading: Icon(
        Icons.music_note,
        color: isPlaying ? scheme.primary : null,
      ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: isPlaying ? TextStyle(color: scheme.primary) : null,
      ),
      subtitle: Text(
        '${track.artist} • ${track.album}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
