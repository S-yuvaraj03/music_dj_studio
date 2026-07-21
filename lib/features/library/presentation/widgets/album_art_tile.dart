import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/utils/album_art_color_extractor.dart';
import 'package:music_dj_studio/features/library/data/datasources/album_art_datasource.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';

/// Displays an album's art with a dynamically-extracted accent color.
///
/// **Deliberate exception to "zero business logic in widgets":** this
/// widget calls [AlbumArtDataSource] and [AlbumArtColorExtractor]
/// directly rather than through a UseCase/BLoC. That's because this is
/// per-item *media loading* (the same category as `Image.network`), not
/// a business decision - introducing a dedicated BLoC per grid tile
/// would be meaningful over-engineering for "fetch bytes, compute a
/// color, display." Flagging this explicitly rather than silently
/// deviating from the rule.
class AlbumArtTile extends StatelessWidget {
  const AlbumArtTile({required this.album, super.key});

  final Album album;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Color>(
      future: _resolveAccentColor(),
      builder: (BuildContext context, AsyncSnapshot<Color> snapshot) {
        final Color accent = snapshot.data ??
            Theme.of(context).colorScheme.surfaceContainerHighest;

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppConstants.radiusMd),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[accent.withValues(alpha: 0.85), accent],
            ),
          ),
          padding: const EdgeInsets.all(AppConstants.spacingSm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                album.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: _readableTextColor(accent),
                    ),
              ),
              Text(
                '${album.trackCount} tracks',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _readableTextColor(accent).withValues(alpha: 0.8),
                    ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<Color> _resolveAccentColor() async {
    final Uint8List? bytes = await getIt<AlbumArtDataSource>()
        .getAlbumArtBytes(albumArtUri: album.albumArtUri);
    if (bytes == null) return Colors.blueGrey;
    return AlbumArtColorExtractor.extractDominantColor(bytes);
  }

  Color _readableTextColor(Color background) {
    return ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : Colors.black;
  }
}
