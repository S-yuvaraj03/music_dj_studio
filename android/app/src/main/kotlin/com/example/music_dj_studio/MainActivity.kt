package com.example.music_dj_studio

import android.content.ContentUris
import android.content.Intent
import android.media.audiofx.BassBoost
import android.media.audiofx.Equalizer
import android.media.audiofx.Virtualizer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/// Method Channel name - must match [libraryScannerChannelName] in
/// native_library_scanner.dart exactly.
private const val LIBRARY_SCANNER_CHANNEL = "com.musicdjstudio/library_scanner"

/// Minimum track duration in milliseconds - kept in sync with
/// AppConstants.minTrackDurationSeconds (10s) on the Dart side. Native
/// side filters first as the primary defense; Dart's Isolate parser
/// re-checks as a defense-in-depth backstop.
private const val MIN_DURATION_MS = 10_000

/// Player channel names - must match [playerMethodChannelName] and
/// [playerEventChannelName] in native_player_datasource.dart exactly.
private const val PLAYER_METHOD_CHANNEL = "com.musicdjstudio/player"
private const val PLAYER_EVENT_CHANNEL = "com.musicdjstudio/player_events"
private const val EQUALIZER_METHOD_CHANNEL = "com.musicdjstudio/equalizer"
private const val DJ_ENGINE_TEST_CHANNEL = "com.musicdjstudio/dj_engine_test"

/// How often progress ticks are pushed to Dart while playing.
private const val PROGRESS_TICK_MS = 500L

class MainActivity : FlutterActivity() {

    private var eventSink: EventChannel.EventSink? = null
    private var progressHandler: Handler? = null
    private var progressRunnable: Runnable? = null
    private var sleepTimerRunnable: Runnable? = null
    private var playerListenerAttached = false

    // AudioFX effects - lazily created once an audio session exists,
    // attached to the ExoPlayer's audioSessionId. Recreated if the
    // session ID changes (e.g. after certain player reconfigurations).
    private var equalizer: Equalizer? = null
    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var attachedAudioSessionId: Int? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LIBRARY_SCANNER_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "scanAudioFiles" -> scanAudioFilesOnBackgroundThread(result)
                "getAlbumArtBytes" -> getAlbumArtBytesOnBackgroundThread(call, result)
                else -> result.notImplemented()
            }
        }

        // Start the service normally (NOT startForegroundService) - it
        // does not need to be foreground yet, since nothing is playing.
        // Media3's MediaSessionService promotes itself to foreground
        // internally, exactly when play() creates a real notification -
        // that's what satisfies Android's startForeground() timing
        // window. Calling startForegroundService() here instead was the
        // root cause of ForegroundServiceDidNotStartInTimeException: it
        // started a timer with nothing yet to show in the notification.
        startService(Intent(this, PlaybackService::class.java))

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PLAYER_METHOD_CHANNEL
        ).setMethodCallHandler { call, result -> handlePlayerMethodCall(call, result) }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PLAYER_EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                eventSink = sink
                attachPlayerListenerIfNeeded()
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EQUALIZER_METHOD_CHANNEL
        ).setMethodCallHandler { call, result -> handleEqualizerMethodCall(call, result) }

        // Phase 10b: loads and plays a real track through the native
        // Oboe engine. Decoding runs on a background thread - MediaCodec
        // decode of a full track takes real time and must never block
        // the UI thread.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DJ_ENGINE_TEST_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "loadTrack" -> {
                    val deckIndex = call.argument<Int>("deckIndex")
                    val filePath = call.argument<String>("filePath")
                    if (deckIndex == null || filePath == null) {
                        result.error(
                            "BAD_ARGS",
                            "deckIndex and filePath are required",
                            null
                        )
                        return@setMethodCallHandler
                    }
                    Thread {
                        val decoded = AudioDecoder.decode(filePath)
                        Handler(Looper.getMainLooper()).post {
                            if (decoded == null) {
                                result.error(
                                    "DECODE_FAILED",
                                    "Could not decode audio file",
                                    null
                                )
                            } else {
                                val success = DjNativeEngine.nativeLoadTrack(
                                    deckIndex,
                                    decoded.pcmFloatData,
                                    decoded.sampleRate,
                                    decoded.channelCount
                                )
                                result.success(success)
                            }
                        }
                    }.start()
                }
                "play" -> {
                    val deckIndex = call.argument<Int>("deckIndex") ?: 0
                    DjNativeEngine.nativePlayDeck(deckIndex)
                    result.success(null)
                }
                "pause" -> {
                    val deckIndex = call.argument<Int>("deckIndex") ?: 0
                    DjNativeEngine.nativePauseDeck(deckIndex)
                    result.success(null)
                }
                "setGain" -> {
                    val deckIndex = call.argument<Int>("deckIndex") ?: 0
                    val gain = call.argument<Double>("gain")?.toFloat() ?: 1.0f
                    DjNativeEngine.nativeSetDeckGain(deckIndex, gain)
                    result.success(null)
                }
                "setCrossfader" -> {
                    val position = call.argument<Double>("position")?.toFloat() ?: 0.5f
                    val curve = call.argument<Int>("curve") ?: 0
                    DjNativeEngine.nativeSetCrossfader(position, curve)
                    result.success(null)
                }
                "stop" -> {
                    DjNativeEngine.nativeStop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun player(): ExoPlayer? = PlaybackService.instance?.getPlayer()

    private fun attachPlayerListenerIfNeeded() {
        val p = player() ?: return
        if (playerListenerAttached) return
        playerListenerAttached = true

        p.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                when (playbackState) {
                    Player.STATE_BUFFERING -> sendStatus("buffering")
                    Player.STATE_ENDED -> {
                        sendStatus("completed")
                        eventSink?.success(mapOf("type" to "trackCompleted"))
                    }
                    Player.STATE_READY -> sendStatus(if (p.isPlaying) "playing" else "paused")
                    Player.STATE_IDLE -> sendStatus("idle")
                }
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                sendStatus(if (isPlaying) "playing" else "paused")
                if (isPlaying) startProgressTicker() else stopProgressTicker()
            }

            override fun onMediaItemTransition(mediaItem: androidx.media3.common.MediaItem?, reason: Int) {
                eventSink?.success(
                    mapOf("type" to "currentIndexChanged", "index" to p.currentMediaItemIndex)
                )
            }
        })
    }

    private fun sendStatus(value: String) {
        eventSink?.success(mapOf("type" to "status", "value" to value))
    }

    private fun startProgressTicker() {
        stopProgressTicker()
        val handler = Handler(Looper.getMainLooper())
        progressHandler = handler
        val runnable = object : Runnable {
            override fun run() {
                val p = player()
                if (p != null) {
                    eventSink?.success(
                        mapOf(
                            "type" to "progress",
                            "positionMs" to p.currentPosition,
                            "durationMs" to (if (p.duration > 0) p.duration else 0)
                        )
                    )
                }
                handler.postDelayed(this, PROGRESS_TICK_MS)
            }
        }
        progressRunnable = runnable
        handler.post(runnable)
    }

    private fun stopProgressTicker() {
        progressRunnable?.let { progressHandler?.removeCallbacks(it) }
        progressRunnable = null
    }

    private fun handlePlayerMethodCall(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val p = player()
        if (p == null) {
            result.error("NO_PLAYER", "Playback service not ready yet", null)
            return
        }
        attachPlayerListenerIfNeeded()

        when (call.method) {
            "setQueue" -> {
                @Suppress("UNCHECKED_CAST")
                val items = call.argument<List<Map<*, *>>>("items") ?: emptyList()
                val startIndex = call.argument<Int>("startIndex") ?: 0
                val mediaItems = items.map { buildMediaItem(it) }
                p.setMediaItems(mediaItems, startIndex, 0L)
                p.prepare()
                result.success(null)
            }
            "play" -> { p.play(); result.success(null) }
            "pause" -> { p.pause(); result.success(null) }
            "stop" -> { p.stop(); stopProgressTicker(); result.success(null) }
            "skipNext" -> { p.seekToNextMediaItem(); result.success(null) }
            "skipPrevious" -> { p.seekToPreviousMediaItem(); result.success(null) }
            "moveQueueItem" -> {
                val fromIndex = call.argument<Int>("fromIndex") ?: 0
                val toIndex = call.argument<Int>("toIndex") ?: 0
                p.moveMediaItem(fromIndex, toIndex)
                result.success(null)
            }
            "addToQueue" -> {
                @Suppress("UNCHECKED_CAST")
                val item = call.argument<Map<*, *>>("item")
                if (item != null) {
                    p.addMediaItem(buildMediaItem(item))
                }
                result.success(null)
            }
            "seekTo" -> {
                val positionMs = (call.argument<Number>("positionMs") ?: 0).toLong()
                p.seekTo(positionMs)
                result.success(null)
            }
            "setPlaybackSpeed" -> {
                val speed = (call.argument<Number>("speed") ?: 1.0).toFloat()
                p.setPlaybackSpeed(speed)
                result.success(null)
            }
            "setShuffleModeEnabled" -> {
                p.shuffleModeEnabled = call.argument<Boolean>("enabled") ?: false
                result.success(null)
            }
            "setRepeatMode" -> {
                p.repeatMode = when (call.argument<String>("mode")) {
                    "one" -> Player.REPEAT_MODE_ONE
                    "all" -> Player.REPEAT_MODE_ALL
                    else -> Player.REPEAT_MODE_OFF
                }
                result.success(null)
            }
            "setSleepTimer" -> {
                sleepTimerRunnable?.let { progressHandler?.removeCallbacks(it) }
                val durationMs = call.argument<Number>("durationMs")?.toLong()
                if (durationMs != null) {
                    val runnable = Runnable { player()?.pause() }
                    sleepTimerRunnable = runnable
                    Handler(Looper.getMainLooper()).postDelayed(runnable, durationMs)
                } else {
                    sleepTimerRunnable = null
                }
                result.success(null)
            }
            "getCurrentPosition" -> result.success(p.currentPosition)
            else -> result.notImplemented()
        }
    }

    /// Lazily creates (or re-creates, if the audio session changed)
    /// the AudioFX effects bound to the ExoPlayer's current
    /// audioSessionId. Returns false if there's no active session yet
    /// (e.g. nothing has played), in which case the caller should treat
    /// the equalizer as unsupported for now rather than erroring.
    private fun ensureEffectsAttached(): Boolean {
        val p = player() ?: return false
        val sessionId = p.audioSessionId
        if (sessionId == android.media.audiofx.AudioEffect.ERROR_BAD_VALUE || sessionId == 0) {
            return false
        }
        if (attachedAudioSessionId == sessionId && equalizer != null) return true

        // Session changed (or first time) - release any previous
        // effects before attaching fresh ones to the new session.
        releaseEffects()

        equalizer = try {
            Equalizer(0, sessionId).apply { enabled = true }
        } catch (e: Exception) {
            null
        }
        bassBoost = try {
            BassBoost(0, sessionId).apply { enabled = true }
        } catch (e: Exception) {
            null
        }
        virtualizer = try {
            Virtualizer(0, sessionId).apply { enabled = true }
        } catch (e: Exception) {
            null
        }
        attachedAudioSessionId = sessionId
        return equalizer != null
    }

    private fun releaseEffects() {
        equalizer?.release()
        bassBoost?.release()
        virtualizer?.release()
        equalizer = null
        bassBoost = null
        virtualizer = null
    }

    private fun handleEqualizerMethodCall(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        when (call.method) {
            "getCapabilities" -> {
                if (!ensureEffectsAttached()) {
                    result.success(mapOf("isSupported" to false))
                    return
                }
                val eq = equalizer!!
                val bands = eq.numberOfBands.toInt()
                val range = eq.bandLevelRange
                val centerFreqs = (0 until bands).map { eq.getCenterFreq(it.toShort()) / 1000 }
                val presetNames = (0 until eq.numberOfPresets.toInt()).map {
                    eq.getPresetName(it.toShort())
                }
                result.success(
                    mapOf(
                        "isSupported" to true,
                        "numberOfBands" to bands,
                        "minLevelMillibels" to range[0].toInt(),
                        "maxLevelMillibels" to range[1].toInt(),
                        "centerFrequenciesHz" to centerFreqs,
                        "nativePresetNames" to presetNames,
                        "bassBoostSupported" to (bassBoost?.strengthSupported ?: false),
                        "virtualizerSupported" to (virtualizer?.strengthSupported ?: false)
                    )
                )
            }
            "setEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: true
                equalizer?.enabled = enabled
                result.success(null)
            }
            "getCurrentBandLevels" -> {
                if (!ensureEffectsAttached()) {
                    result.success(emptyList<Int>())
                    return
                }
                val eq = equalizer!!
                val levels = (0 until eq.numberOfBands.toInt()).map {
                    eq.getBandLevel(it.toShort()).toInt()
                }
                result.success(levels)
            }
            "setBandLevel" -> {
                if (!ensureEffectsAttached()) {
                    result.error("NO_SESSION", "No active audio session", null)
                    return
                }
                val bandIndex = call.argument<Int>("bandIndex") ?: 0
                val level = call.argument<Int>("levelMillibels") ?: 0
                equalizer?.setBandLevel(bandIndex.toShort(), level.toShort())
                result.success(null)
            }
            "applyNativePreset" -> {
                val presetIndex = call.argument<Int>("presetIndex") ?: 0
                equalizer?.usePreset(presetIndex.toShort())
                result.success(null)
            }
            "setBassBoostStrength" -> {
                val strength = call.argument<Int>("strength") ?: 0
                bassBoost?.setStrength(strength.toShort())
                result.success(null)
            }
            "setVirtualizerStrength" -> {
                val strength = call.argument<Int>("strength") ?: 0
                virtualizer?.setStrength(strength.toShort())
                result.success(null)
            }
            "resetToFlat" -> {
                val eq = equalizer
                if (eq != null) {
                    for (band in 0 until eq.numberOfBands.toInt()) {
                        eq.setBandLevel(band.toShort(), 0)
                    }
                }
                bassBoost?.setStrength(0)
                virtualizer?.setStrength(0)
                result.success(null)
            }
            "applyBandLevelsAndEffects" -> {
                if (!ensureEffectsAttached()) {
                    result.error("NO_SESSION", "No active audio session", null)
                    return
                }
                @Suppress("UNCHECKED_CAST")
                val bandLevels = call.argument<List<Int>>("bandLevels") ?: emptyList()
                val bassStrength = call.argument<Int>("bassBoostStrength") ?: 0
                val virtStrength = call.argument<Int>("virtualizerStrength") ?: 0
                bandLevels.forEachIndexed { index, level ->
                    equalizer?.setBandLevel(index.toShort(), level.toShort())
                }
                bassBoost?.setStrength(bassStrength.toShort())
                virtualizer?.setStrength(virtStrength.toShort())
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /// Day 5 addition: reads album art bytes from the content:// URI
    /// produced during scanning, via ContentResolver. Returns null
    /// (not an error) if no artwork exists for this album - the Dart
    /// side treats that as "use a fallback color."
    private fun getAlbumArtBytesOnBackgroundThread(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        Thread {
            val albumArtUri = call.argument<String>("albumArtUri")
            val bytes: ByteArray? = if (albumArtUri.isNullOrEmpty()) {
                null
            } else {
                try {
                    contentResolver.openInputStream(Uri.parse(albumArtUri))?.use { it.readBytes() }
                } catch (e: Exception) {
                    null
                }
            }
            Handler(Looper.getMainLooper()).post {
                result.success(bytes)
            }
        }.start()
    }

    /// Runs the MediaStore query on a plain background Thread (no
    /// coroutines dependency needed) and posts the result back to the
    /// main thread, as MethodChannel results must be delivered there.
    private fun scanAudioFilesOnBackgroundThread(result: MethodChannel.Result) {
        Thread {
            val tracks = queryMediaStoreAudio()
            Handler(Looper.getMainLooper()).post {
                result.success(tracks)
            }
        }.start()
    }

    private fun queryMediaStoreAudio(): List<Map<String, Any?>> {
        val tracks = mutableListOf<Map<String, Any?>>()

        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.DATE_MODIFIED
        )

        val selection = "${MediaStore.Audio.Media.DURATION} >= ? AND ${MediaStore.Audio.Media.IS_MUSIC} != 0"
        val selectionArgs = arrayOf(MIN_DURATION_MS.toString())

        contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            null
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val dataCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
            val dateModifiedCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_MODIFIED)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val albumId = cursor.getLong(albumIdCol)
                val albumArtUri = ContentUris.withAppendedId(
                    Uri.parse("content://media/external/audio/albumart"),
                    albumId
                ).toString()

                tracks.add(
                    mapOf(
                        "id" to id.toString(),
                        "title" to cursor.getString(titleCol),
                        "artist" to cursor.getString(artistCol),
                        "album" to cursor.getString(albumCol),
                        "albumId" to albumId.toString(),
                        "durationMs" to cursor.getLong(durationCol),
                        "filePath" to cursor.getString(dataCol),
                        "albumArtUri" to albumArtUri,
                        // DATE_MODIFIED is stored in seconds by MediaStore.
                        "dateModifiedEpochMs" to cursor.getLong(dateModifiedCol) * 1000
                    )
                )
            }
        }

        return tracks
    }

    override fun onDestroy() {
        // Day 9 addition: release AudioFX effects to avoid leaking
        // native resources - the ExoPlayer/PlaybackService itself
        // already handles its own cleanup independently.
        releaseEffects()
        // Day 10 Phase 10a addition: stop the native Oboe test engine.
        DjNativeEngine.nativeStop()
        super.onDestroy()
    }
}
