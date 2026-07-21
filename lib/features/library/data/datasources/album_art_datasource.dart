import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:music_dj_studio/features/library/data/datasources/native_library_scanner.dart';

/// Fetches raw album art bytes from native code, for use with
/// [AlbumArtColorExtractor]. Uses the same `libraryScannerChannelName`
/// channel Day 4 created, with one new method case (`getAlbumArtBytes`)
/// added to both native sides - additive, `scanAudioFiles` untouched.
class AlbumArtDataSource {
  const AlbumArtDataSource();

  static const MethodChannel _channel = MethodChannel(
    libraryScannerChannelName,
  );

  /// [albumArtUri] is used on Android (content:// URI from the scan
  /// result). [trackId] is used on iOS, which has no album-art URI and
  /// instead looks the artwork up again via the track's persistentID.
  /// Returns null if no artwork is available for this track/album.
  Future<Uint8List?> getAlbumArtBytes({
    String? albumArtUri,
    String? trackId,
  }) async {
    final Uint8List? bytes = await _channel.invokeMethod<Uint8List>(
      'getAlbumArtBytes',
      <String, String?>{
        'albumArtUri': albumArtUri,
        'trackId': trackId,
      },
    );
    return bytes;
  }
}
