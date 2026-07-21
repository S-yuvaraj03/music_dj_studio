import 'package:music_dj_studio/features/library/domain/entities/media_permission_status.dart';
import 'package:permission_handler/permission_handler.dart';

/// Wraps `permission_handler` for the one permission this feature needs.
class MediaPermissionDataSource {
  const MediaPermissionDataSource();

  /// Requests permission, showing the system dialog if the OS still
  /// allows one. Returns the resulting status - importantly including
  /// [MediaPermissionStatus.permanentlyDenied], which the caller must
  /// handle differently (no dialog will ever show again for it).
  Future<MediaPermissionStatus> requestPermission() async {
    final PermissionStatus status = await Permission.audio.request();
    return _mapStatus(status);
  }

  /// Reads the current status without prompting - used to re-check when
  /// the app resumes from background, in case the user changed the
  /// permission in system Settings while the app was backgrounded.
  Future<MediaPermissionStatus> checkStatus() async {
    final PermissionStatus status = await Permission.audio.status;
    return _mapStatus(status);
  }

  /// Opens the app's system Settings page - the only remaining path
  /// forward once permission is permanently denied.
  Future<void> openSettings() => openAppSettings();

  MediaPermissionStatus _mapStatus(PermissionStatus status) {
    if (status.isGranted) return MediaPermissionStatus.granted;
    if (status.isPermanentlyDenied) {
      return MediaPermissionStatus.permanentlyDenied;
    }
    return MediaPermissionStatus.denied;
  }
}
