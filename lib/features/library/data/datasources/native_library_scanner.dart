import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/features/library/data/models/track_hive_model.dart';

/// Method Channel name - must match exactly on the Android (Kotlin) and
/// iOS (Swift) sides.
const String libraryScannerChannelName = 'com.musicdjstudio/library_scanner';

/// The only class that talks to the native scanning code. Android returns
/// real MediaStore results (with filesystem paths); iOS returns
/// MPMediaQuery results (with `ipod-library://` asset URLs - see the
/// platform note on `Track.filePath`).
class NativeLibraryScanner {
  const NativeLibraryScanner();

  static const MethodChannel _channel = MethodChannel(
    libraryScannerChannelName,
  );

  /// Invokes the native scan and returns parsed [TrackHiveModel]s. Parsing
  /// (including the >=10s filter) runs in a background Isolate via
  /// [compute] so a large library never blocks the UI thread - the
  /// native side has already done the expensive MediaStore/MPMediaQuery
  /// work on its own background thread before returning here.
  Future<List<TrackHiveModel>> scanAudioFiles() async {
    final List<dynamic> rawResults =
        await _channel.invokeMethod<List<dynamic>>('scanAudioFiles') ??
            <dynamic>[];

    final List<Map<String, dynamic>> castResults = rawResults
        .cast<Map<Object?, Object?>>()
        .map(Map<String, dynamic>.from)
        .toList();

    return compute(_parseTracksInIsolate, castResults);
  }
}

/// Runs in a background Isolate (via [compute]). Must be a top-level
/// function - Isolates cannot invoke instance methods.
List<TrackHiveModel> _parseTracksInIsolate(
  List<Map<String, dynamic>> rawTracks,
) {
  final List<TrackHiveModel> parsed = <TrackHiveModel>[];

  for (final Map<String, dynamic> raw in rawTracks) {
    final int durationMs = (raw['durationMs'] as num?)?.toInt() ?? 0;
    final int minDurationMs = AppConstants.minTrackDurationSeconds * 1000;

    // Defense in depth: native side already filters by duration, but we
    // guard again here in case a platform implementation is incomplete.
    if (durationMs < minDurationMs) continue;

    final String? filePath = raw['filePath'] as String?;
    final String? id = raw['id'] as String?;
    if (filePath == null || id == null) continue;

    parsed.add(
      TrackHiveModel(
        id: id,
        title: (raw['title'] as String?) ?? 'Unknown Title',
        artist: (raw['artist'] as String?) ?? 'Unknown Artist',
        album: (raw['album'] as String?) ?? 'Unknown Album',
        albumId: raw['albumId'] as String?,
        durationMs: durationMs,
        filePath: filePath,
        albumArtUri: raw['albumArtUri'] as String?,
        dateModifiedEpochMs:
            (raw['dateModifiedEpochMs'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  return parsed;
}
