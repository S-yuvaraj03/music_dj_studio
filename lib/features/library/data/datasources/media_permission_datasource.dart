import 'package:permission_handler/permission_handler.dart';

/// Wraps `permission_handler` for the one permission this feature needs.
/// Isolated in its own tiny class so the Repository doesn't depend on the
/// permission_handler package directly.
class MediaPermissionDataSource {
  const MediaPermissionDataSource();

  Future<bool> requestPermission() async {
    // `Permission.audio` covers Android 13+'s READ_MEDIA_AUDIO; the
    // permission_handler package maps this to the correct legacy
    // permission automatically on older Android versions, and to
    // NSAppleMusicUsageDescription on iOS.
    final PermissionStatus status = await Permission.audio.request();
    return status.isGranted;
  }
}
