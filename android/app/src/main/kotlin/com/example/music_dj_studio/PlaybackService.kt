package com.example.music_dj_studio

import android.app.PendingIntent
import android.content.Intent
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService

/// Owns the single [ExoPlayer] instance and its [MediaSession] for the
/// whole app. Media3's MediaSessionService automatically:
/// - keeps playback alive in the background (foreground service)
/// - generates the lock-screen / notification media controls from the
///   MediaSession's current MediaItem metadata (title/artist/artwork)
/// - routes system-level play/pause/skip (from the notification, lock
///   screen, or a Bluetooth headset button) back into this ExoPlayer
///
/// No manual NotificationCompat/MediaSessionCompat code is needed - this
/// is the modern, Google-recommended approach, and satisfies "Background
/// playback, notification controls, lock screen controls" from the
/// project spec through first-party AndroidX APIs (not a third-party
/// Flutter audio plugin - consistent with the Method Channel rule).
class PlaybackService : MediaSessionService() {

    private var player: ExoPlayer? = null
    private var mediaSession: MediaSession? = null

    /// Exposes the live player to MainActivity's MethodChannel handler.
    /// Same-process direct reference - legitimate here since the
    /// service and activity always run in the same Dart/Flutter host
    /// process for this app (no separate `:process` declared).
    companion object {
        var instance: PlaybackService? = null
    }

    override fun onCreate() {
        super.onCreate()
        instance = this

        val exoPlayer = ExoPlayer.Builder(this).build()
        player = exoPlayer

        val sessionActivityIntent = packageManager
            .getLaunchIntentForPackage(packageName)
            ?.let { intent ->
                PendingIntent.getActivity(
                    this, 0, intent,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                )
            }

        val sessionBuilder = MediaSession.Builder(this, exoPlayer)
        if (sessionActivityIntent != null) {
            sessionBuilder.setSessionActivity(sessionActivityIntent)
        }
        mediaSession = sessionBuilder.build()
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? =
        mediaSession

    fun getPlayer(): ExoPlayer? = player

    override fun onDestroy() {
        mediaSession?.run {
            player.release()
            release()
            mediaSession = null
        }
        instance = null
        super.onDestroy()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Stop playback and the foreground service when the user swipes
        // the app away from recents - standard music-app behavior
        // rather than lingering silently.
        val p = player
        if (p == null || !p.playWhenReady || p.mediaItemCount == 0) {
            stopSelf()
        }
    }
}

/// Helper to build a Media3 [MediaItem] from the map Dart sends over the
/// player MethodChannel - top-level so both MainActivity and
/// PlaybackService can use it without duplicating logic.
fun buildMediaItem(item: Map<*, *>): MediaItem {
    val filePath = item["filePath"] as? String ?: ""
    val metadata = MediaMetadata.Builder()
        .setTitle(item["title"] as? String)
        .setArtist(item["artist"] as? String)
        .setAlbumTitle(item["album"] as? String)
        .build()

    return MediaItem.Builder()
        .setMediaId(item["trackId"] as? String ?: filePath)
        .setUri(filePath)
        .setMediaMetadata(metadata)
        .build()
}
