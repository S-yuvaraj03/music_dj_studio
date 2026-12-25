import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/di/injection_container.dart';
import '../../data/datasources/album_art_datasource.dart';

/// A song's album art as a small square, with a plain album icon when the
/// song has none (or while it loads).
///
/// Like [AlbumArtTile], this reads the art through [AlbumArtDataSource]
/// directly: it is per-item media loading (the same category as
/// `Image.network`), not a business decision. The bytes are fetched once per
/// song - not on every rebuild of the screen around it.
class TrackArt extends StatefulWidget {
  const TrackArt({
    required this.albumArtUri,
    required this.trackId,
    this.size = 48,
    super.key,
  });

  final String? albumArtUri;
  final String trackId;
  final double size;

  @override
  State<TrackArt> createState() => _TrackArtState();
}

class _TrackArtState extends State<TrackArt> {
  Uint8List? _bytes;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TrackArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.albumArtUri != widget.albumArtUri ||
        oldWidget.trackId != widget.trackId) {
      _bytes = null;
      _load();
    }
  }

  Future<void> _load() async {
    final int request = ++_request;
    Uint8List? bytes;
    try {
      bytes = await getIt<AlbumArtDataSource>().getAlbumArtBytes(
        albumArtUri: widget.albumArtUri,
        trackId: widget.trackId,
      );
    } on Exception {
      bytes = null; // no art is not an error: the icon is shown
    }
    // A newer song may have been asked for while this one loaded.
    if (!mounted || request != _request) return;
    setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = _bytes;
    final double pixels = widget.size * MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox.square(
        dimension: widget.size,
        child: bytes == null
            ? ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Icon(Icons.album, size: widget.size * 0.6),
              )
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                cacheWidth: pixels.round(),
              ),
      ),
    );
  }
}
