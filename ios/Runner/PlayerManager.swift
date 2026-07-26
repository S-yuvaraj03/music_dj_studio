import AVFoundation
import Flutter
import MediaPlayer

/// Owns the single AVQueuePlayer instance and lock-screen integration
/// for the whole app.
///
/// **Honest scope note:** AVQueuePlayer has a simpler native queue model
/// than Android's ExoPlayer - it has no built-in shuffle/repeat-all
/// concept, so those are implemented here manually (reshuffling/
/// rebuilding the queue). This is a solid, working baseline; edge cases
/// around skip-previous history across a shuffled+repeated queue may
/// need further refinement after on-device testing, flagged here rather
/// than silently claiming full parity with the Android implementation.
final class PlayerManager: NSObject {
    static let shared = PlayerManager()

    private let player = AVQueuePlayer()
    private var orderedItems: [AVPlayerItem] = []
    private var orderedTrackIds: [String] = []
    private var shuffleEnabled = false
    private var repeatMode = "off" // "off" | "one" | "all"
    private var progressTimer: Timer?
    private var sleepTimer: Timer?
    private var eventSink: FlutterEventSink?
    private var endObserver: NSObjectProtocol?

    private override init() {
        super.init()
        configureAudioSession()
        configureRemoteCommands()
    }

    func setEventSink(_ sink: FlutterEventSink?) {
        eventSink = sink
    }

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Non-fatal - playback may still work without background
            // audio in some configurations; not worth crashing over.
        }
    }

    /// Wires system-level controls (lock screen, Control Center,
    /// Bluetooth headset buttons) back into this player - the iOS
    /// equivalent of Android's MediaSession auto-routing.
    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            self?.play(); return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.pause(); return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            self?.skipToNext(); return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            self?.skipToPrevious(); return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self?.seekTo(positionMs: Int(e.positionTime * 1000))
            return .success
        }
    }

    func setQueue(items: [[String: Any?]], startIndex: Int) {
        removeEndObserver()
        player.removeAllItems()

        orderedItems = items.compactMap { item in
            guard let filePath = item["filePath"] as? String,
                  let url = URL(string: filePath) else { return nil }
            return AVPlayerItem(url: url)
        }
        orderedTrackIds = items.compactMap { $0["trackId"] as? String }

        let startAt = min(max(startIndex, 0), max(orderedItems.count - 1, 0))
        let playOrder = Array(orderedItems[startAt...])
        for item in playOrder {
            player.insert(item, after: player.items().last)
        }

        observeCurrentItemEnd()
        updateNowPlayingInfo(items: items, index: startAt)
        sendEvent(["type": "currentIndexChanged", "index": startAt])
    }

    func play() {
        player.play()
        sendEvent(["type": "status", "value": "playing"])
        startProgressTimer()
    }

    func pause() {
        player.pause()
        sendEvent(["type": "status", "value": "paused"])
        stopProgressTimer()
    }

    func stop() {
        player.pause()
        player.removeAllItems()
        stopProgressTimer()
        sendEvent(["type": "status", "value": "idle"])
    }

    func skipToNext() {
        player.advanceToNextItem()
        reportCurrentIndex()
        observeCurrentItemEnd()
    }

    /// AVQueuePlayer has no native "previous" - rebuild the queue
    /// starting one index back in our own ordered list.
    func skipToPrevious() {
        guard let current = player.currentItem,
              let currentOrderedIndex = orderedItems.firstIndex(of: current),
              currentOrderedIndex > 0 else { return }
        rebuildQueue(startIndex: currentOrderedIndex - 1)
    }

    func seekTo(positionMs: Int) {
        let time = CMTime(seconds: Double(positionMs) / 1000.0, preferredTimescale: 1000)
        player.seek(to: time)
    }

    func setPlaybackSpeed(_ speed: Double) {
        player.rate = Float(speed)
    }

    /// **Honest limitation:** AVQueuePlayer has no native "move item"
    /// API. This reorders our own `orderedItems` array and, if the move
    /// affects items still ahead in the queue, rebuilds the player's
    /// queue from the current position - the currently-playing item
    /// itself is never moved mid-playback. Reordering items that have
    /// already played (behind the current index) has no visible effect
    /// on playback and is mostly bookkeeping for the Queue screen's
    /// list order.
    func moveQueueItem(fromIndex: Int, toIndex: Int) {
        guard fromIndex >= 0, fromIndex < orderedItems.count,
              toIndex >= 0, toIndex < orderedItems.count else { return }
        let moved = orderedItems.remove(at: fromIndex)
        orderedItems.insert(moved, at: toIndex)

        guard let current = player.currentItem,
              let currentOrderedIndex = orderedItems.firstIndex(of: current) else { return }
        rebuildQueue(startIndex: currentOrderedIndex)
    }

    /// Appends a track to the end of the queue without interrupting
    /// current playback.
    func addToQueue(item: [String: Any?]) {
        guard let filePath = item["filePath"] as? String,
              let url = URL(string: filePath) else { return }
        let newItem = AVPlayerItem(url: url)
        orderedItems.append(newItem)
        if let trackId = item["trackId"] as? String {
            orderedTrackIds.append(trackId)
        }
        player.insert(newItem, after: player.items().last)
    }

    func setShuffleEnabled(_ enabled: Bool) {
        shuffleEnabled = enabled
        guard let current = player.currentItem,
              let currentOrderedIndex = orderedItems.firstIndex(of: current) else { return }
        if enabled {
            orderedItems = [orderedItems[currentOrderedIndex]] +
                orderedItems.enumerated()
                    .filter { $0.offset != currentOrderedIndex }
                    .map { $0.element }
                    .shuffled()
            rebuildQueue(startIndex: 0)
        }
    }

    func setRepeatMode(_ mode: String) {
        repeatMode = mode
    }

    func setSleepTimer(durationMs: Int?) {
        sleepTimer?.invalidate()
        guard let durationMs = durationMs else { return }
        sleepTimer = Timer.scheduledTimer(
            withTimeInterval: Double(durationMs) / 1000.0,
            repeats: false
        ) { [weak self] _ in self?.pause() }
    }

    func getCurrentPositionMs() -> Int {
        Int(player.currentTime().seconds * 1000)
    }

    private func rebuildQueue(startIndex: Int) {
        removeEndObserver()
        player.removeAllItems()
        let playOrder = Array(orderedItems[startIndex...])
        for item in playOrder {
            item.seek(to: .zero, completionHandler: nil)
            player.insert(item, after: player.items().last)
        }
        observeCurrentItemEnd()
        reportCurrentIndex()
        player.play()
    }

    private func reportCurrentIndex() {
        guard let current = player.currentItem,
              let index = orderedItems.firstIndex(of: current) else { return }
        sendEvent(["type": "currentIndexChanged", "index": index])
    }

    private func observeCurrentItemEnd() {
        removeEndObserver()
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            self?.handleItemEnded()
        }
    }

    private func removeEndObserver() {
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
            endObserver = nil
        }
    }

    private func handleItemEnded() {
        sendEvent(["type": "trackCompleted"])

        if repeatMode == "one", let current = player.currentItem {
            current.seek(to: .zero, completionHandler: nil)
            player.insert(current, after: nil)
            player.play()
            return
        }

        if player.items().isEmpty {
            if repeatMode == "all" {
                rebuildQueue(startIndex: 0)
            } else {
                sendEvent(["type": "status", "value": "completed"])
                stopProgressTimer()
            }
            return
        }

        reportCurrentIndex()
        observeCurrentItemEnd()
    }

    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self, let current = self.player.currentItem else { return }
            let positionMs = Int(self.player.currentTime().seconds * 1000)
            let durationMs = current.duration.seconds.isFinite
                ? Int(current.duration.seconds * 1000) : 0
            self.sendEvent([
                "type": "progress",
                "positionMs": positionMs,
                "durationMs": durationMs
            ])
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func updateNowPlayingInfo(items: [[String: Any?]], index: Int) {
        guard index >= 0, index < items.count else { return }
        let item = items[index]
        let info: [String: Any] = [
            MPMediaItemPropertyTitle: item["title"] as? String ?? "",
            MPMediaItemPropertyArtist: item["artist"] as? String ?? "",
            MPMediaItemPropertyAlbumTitle: item["album"] as? String ?? ""
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func sendEvent(_ event: [String: Any?]) {
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(event)
        }
    }
}
