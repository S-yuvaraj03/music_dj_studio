import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

/// Contract for scanning and reading the local music library.
abstract interface class LibraryRepository {
  /// Requests the platform media permission (Android
  /// `READ_MEDIA_AUDIO`/`READ_EXTERNAL_STORAGE`, iOS `NSAppleMusicUsageDescription`).
  /// Returns `true` if granted.
  Future<Result<bool>> requestMediaPermission();

  /// Scans the device for audio files >= 10 seconds, extracts metadata
  /// natively, and persists results to local storage.
  ///
  /// When [incremental] is true (default), only files new or changed
  /// since the last scan are processed - existing entries are left
  /// untouched, and removed files are pruned. When false, a full rescan
  /// is performed.
  Future<Result<int>> scanLibrary({bool incremental = true});

  /// Reads all tracks from local storage - no scanning, no network,
  /// intended to load near-instantly from cache.
  Future<Result<List<Track>>> getAllTracks();
}
