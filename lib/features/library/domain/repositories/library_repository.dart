import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/library/domain/entities/media_permission_status.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

/// Contract for scanning and reading the local music library.
abstract interface class LibraryRepository {
  /// Requests the platform media permission. Returns the resulting
  /// [MediaPermissionStatus] - callers must handle `permanentlyDenied`
  /// distinctly, since no further system dialog will ever appear for it.
  Future<Result<MediaPermissionStatus>> requestMediaPermission();

  /// Reads current permission status with no prompt - used to detect a
  /// permission revoked in system Settings while the app was
  /// backgrounded.
  Future<Result<MediaPermissionStatus>> checkMediaPermissionStatus();

  /// Opens the app's system Settings page.
  Future<Result<void>> openAppSettings();

  /// Scans the device for audio files >= 10 seconds, extracts metadata
  /// natively, and persists results to local storage.
  Future<Result<int>> scanLibrary({bool incremental = true});

  /// Reads all tracks from local storage - no scanning, no network.
  Future<Result<List<Track>>> getAllTracks();
}
