import Flutter
import MediaPlayer
import UIKit

/// Method Channel name - must match `libraryScannerChannelName` in
/// native_library_scanner.dart exactly.
private let libraryScannerChannel = "com.musicdjstudio/library_scanner"

/// Minimum track duration in milliseconds - kept in sync with
/// AppConstants.minTrackDurationSeconds (10s) on the Dart side.
private let minDurationMs: Double = 10_000

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    let controller = window?.rootViewController as! FlutterViewController
    let channel = FlutterMethodChannel(
      name: libraryScannerChannel,
      binaryMessenger: controller.binaryMessenger
    )

    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "scanAudioFiles":
        self?.scanAudioFiles(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Queries the user's iPod library via MPMediaQuery on a background
  /// queue, per Apple's sandboxing model - there is no accessible
  /// filesystem path for library audio on iOS (see the platform note on
  /// `Track.filePath` in the Dart entity). `assetURL` (an
  /// `ipod-library://` URL) is what our native player uses for playback
  /// later.
  ///
  /// Requires `NSAppleMusicUsageDescription` in Info.plist, and the user
  /// must have granted Media Library access (handled by
  /// `permission_handler` on the Dart side before this is ever called).
  private func scanAudioFiles(result: @escaping FlutterResult) {
    DispatchQueue.global(qos: .userInitiated).async {
      let query = MPMediaQuery.songs()
      var tracks: [[String: Any?]] = []

      for item in query.items ?? [] {
        let durationMs = item.playbackDuration * 1000
        guard durationMs >= minDurationMs else { continue }
        guard let assetURL = item.assetURL else { continue }

        let dateModifiedMs = (item.lastPlayedDate ?? item.dateAdded).timeIntervalSince1970 * 1000

        tracks.append([
          "id": String(item.persistentID),
          "title": item.title ?? "Unknown Title",
          "artist": item.artist ?? "Unknown Artist",
          "album": item.albumTitle ?? "Unknown Album",
          "albumId": item.albumPersistentID != 0 ? String(item.albumPersistentID) : nil,
          "durationMs": Int(durationMs),
          "filePath": assetURL.absoluteString,
          "albumArtUri": nil as String?,
          "dateModifiedEpochMs": Int(dateModifiedMs)
        ])
      }

      DispatchQueue.main.async {
        result(tracks)
      }
    }
  }
}
