import Flutter
import MediaPlayer
import UIKit

/// Method Channel name - must match `libraryScannerChannelName` in
/// native_library_scanner.dart exactly.
private let libraryScannerChannel = "com.musicdjstudio/library_scanner"

/// Minimum track duration in milliseconds - kept in sync with
/// AppConstants.minTrackDurationSeconds (10s) on the Dart side.
private let minDurationMs: Double = 10_000

/// Player channel names - must match `playerMethodChannelName` and
/// `playerEventChannelName` in native_player_datasource.dart exactly.
private let playerMethodChannel = "com.musicdjstudio/player"
private let playerEventChannel = "com.musicdjstudio/player_events"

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
      case "getAlbumArtBytes":
        self?.getAlbumArtBytes(call: call, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let playerChannel = FlutterMethodChannel(
      name: playerMethodChannel,
      binaryMessenger: controller.binaryMessenger
    )
    playerChannel.setMethodCallHandler { call, result in
      handlePlayerMethodCall(call: call, result: result)
    }

    let playerEvents = FlutterEventChannel(
      name: playerEventChannel,
      binaryMessenger: controller.binaryMessenger
    )
    playerEvents.setStreamHandler(PlayerStreamHandler())

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func handlePlayerMethodCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let manager = PlayerManager.shared
    switch call.method {
    case "setQueue":
      guard let args = call.arguments as? [String: Any],
            let items = args["items"] as? [[String: Any?]],
            let startIndex = args["startIndex"] as? Int else {
        result(nil); return
      }
      manager.setQueue(items: items, startIndex: startIndex)
      result(nil)
    case "play":
      manager.play(); result(nil)
    case "pause":
      manager.pause(); result(nil)
    case "stop":
      manager.stop(); result(nil)
    case "skipNext":
      manager.skipToNext(); result(nil)
    case "skipPrevious":
      manager.skipToPrevious(); result(nil)
    case "moveQueueItem":
      let args = call.arguments as? [String: Any]
      let fromIndex = args?["fromIndex"] as? Int ?? 0
      let toIndex = args?["toIndex"] as? Int ?? 0
      manager.moveQueueItem(fromIndex: fromIndex, toIndex: toIndex)
      result(nil)
    case "addToQueue":
      if let args = call.arguments as? [String: Any],
         let item = args["item"] as? [String: Any?] {
        manager.addToQueue(item: item)
      }
      result(nil)
    case "seekTo":
      let positionMs = (call.arguments as? [String: Any])?["positionMs"] as? Int ?? 0
      manager.seekTo(positionMs: positionMs)
      result(nil)
    case "setPlaybackSpeed":
      let speed = (call.arguments as? [String: Any])?["speed"] as? Double ?? 1.0
      manager.setPlaybackSpeed(speed)
      result(nil)
    case "setShuffleModeEnabled":
      let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? false
      manager.setShuffleEnabled(enabled)
      result(nil)
    case "setRepeatMode":
      let mode = (call.arguments as? [String: Any])?["mode"] as? String ?? "off"
      manager.setRepeatMode(mode)
      result(nil)
    case "setSleepTimer":
      let durationMs = (call.arguments as? [String: Any])?["durationMs"] as? Int
      manager.setSleepTimer(durationMs: durationMs)
      result(nil)
    case "getCurrentPosition":
      result(manager.getCurrentPositionMs())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Day 5 addition: iOS has no album-art URI (unlike Android's
  /// content:// scheme), so we re-look-up the MPMediaItem by its
  /// persistentID (`trackId`) and pull artwork image data from it.
  /// Returns nil (not an error) if no artwork exists - the Dart side
  /// treats that as "use a fallback color."
  private func getAlbumArtBytes(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any?],
          let trackIdString = args["trackId"] as? String,
          let persistentId = UInt64(trackIdString) else {
      result(nil)
      return
    }

    DispatchQueue.global(qos: .userInitiated).async {
      let predicate = MPMediaPropertyPredicate(
        value: persistentId,
        forProperty: MPMediaItemPropertyPersistentID
      )
      let query = MPMediaQuery.songs()
      query.addFilterPredicate(predicate)

      let artworkData = query.items?.first?.artwork?
        .image(at: CGSize(width: 200, height: 200))?
        .pngData()

      DispatchQueue.main.async {
        result(artworkData.map { FlutterStandardTypedData(bytes: $0) })
      }
    }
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

/// Bridges PlayerManager's events to the Dart-side EventChannel stream -
/// same role as MainActivity's EventChannel.StreamHandler on Android.
private class PlayerStreamHandler: NSObject, FlutterStreamHandler {
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    PlayerManager.shared.setEventSink(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    PlayerManager.shared.setEventSink(nil)
    return nil
  }
}
