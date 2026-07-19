import 'package:equatable/equatable.dart';

/// Pure business entity for a single scanned audio track.
///
/// [filePath] deserves a platform note: on **Android** this is a real
/// filesystem path (via MediaStore). On **iOS**, Apple's sandboxing means
/// there is no accessible filesystem path for library audio - instead
/// this holds an `ipod-library://` asset URL (from `MPMediaItem.assetURL`)
/// which is playable directly by `AVPlayer`/our native player, but is
/// *not* a path you can do arbitrary file I/O on. Any future code that
/// touches [filePath] must not assume POSIX-path semantics.
class Track extends Equatable {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    required this.filePath,
    required this.dateModifiedEpochMs,
    this.albumId,
    this.albumArtUri,
  });

  /// Stable unique ID for this track (Android: MediaStore `_id` as string;
  /// iOS: `MPMediaItem.persistentID` as string).
  final String id;
  final String title;
  final String artist;
  final String album;
  final String? albumId;
  final int durationMs;
  final String filePath;
  final String? albumArtUri;

  /// Used for incremental-rescan diffing - if unchanged since last scan,
  /// the track is skipped rather than re-processed.
  final int dateModifiedEpochMs;

  @override
  List<Object?> get props => <Object?>[
        id,
        title,
        artist,
        album,
        albumId,
        durationMs,
        filePath,
        albumArtUri,
        dateModifiedEpochMs,
      ];
}
