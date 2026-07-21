/// Distinguishes permission states that need different UI responses.
///
/// [denied] means the system dialog can still be shown again.
/// [permanentlyDenied] means the OS will no longer show a prompt (user
/// selected "don't ask again", or manually revoked it in Settings) - the
/// only way forward is directing the user to the app's Settings page.
enum MediaPermissionStatus { granted, denied, permanentlyDenied }
