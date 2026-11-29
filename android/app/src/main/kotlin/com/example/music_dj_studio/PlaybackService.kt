package com.example.music_dj_studio

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import androidx.media3.session.MediaStyleNotificationHelper

private const val NOTIFICATION_ID = 1
private const val CHANNEL_ID = "music_dj_studio_playback"

/// Owns the single [ExoPlayer] instance and its [MediaSession] for the
/// whole app.
///
/// **Revision note:** this previously relied entirely on Media3's
/// automatic notification builder (`DefaultMediaNotificationProvider`),
/// which is the documented, normally-sufficient approach - but on
/// real-device testing, that automatic path never actually produced a
/// notification despite correct manifest config and a granted runtime
/// permission. Rather than continue relying on an internal behavior we
/// can't directly verify, this now builds and manages the notification
/// **explicitly** via [MediaStyleNotificationHelper] (Media3's own
/// supported API for exactly this manual-control case) and calls
/// `startForeground()` ourselves the moment playback begins. This is
/// the more debuggable, directly-verifiable path and is what actually
/// keeps the service alive as a true foreground service through screen
/// lock - which is what was silently failing before (no crash, no
/// error - just a service that was never really foreground, so Android
/// throttled it once idle, matching the exact reported symptom).
class PlaybackService : MediaSessionService() {

    private var player: ExoPlayer? = null
    private var mediaSession: MediaSession? = null

    companion object {
        var instance: PlaybackService? = null

        // Callers that need the service (and its player) to exist before
        // they can proceed - see MainActivity's first setQueue. Only ever
        // touched on the main thread (Service.onCreate and MethodChannel
        // handlers both run there), so no locking is needed.
        private val whenReadyCallbacks = mutableListOf<() -> Unit>()

        /// Runs [action] once onCreate has finished building the player
        /// and session - immediately, if that has already happened.
        fun whenReady(action: () -> Unit) {
            if (instance?.getPlayer() != null) action() else whenReadyCallbacks.add(action)
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        createNotificationChannel()

        val exoPlayer = ExoPlayer.Builder(this).build()
        // Fix for "playback stops when phone sleeps" (part 1 of 2):
        // ExoPlayer does NOT hold a CPU wake lock by default.
        exoPlayer.setWakeMode(C.WAKE_MODE_LOCAL)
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

        // Fix for "playback stops when phone sleeps" (part 2 of 2, the
        // actual root cause): explicitly manage the foreground
        // notification ourselves instead of relying on Media3's
        // automatic provider, which was never firing on this device.
        exoPlayer.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) {
                updateNotification(isPlaying)
            }

            override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
                updateNotification(exoPlayer.isPlaying)
            }
        })

        // Wake anything waiting for the service. Posted, so the callbacks
        // run after onCreate has fully returned rather than inside it.
        Handler(Looper.getMainLooper()).post {
            val waiting = whenReadyCallbacks.toList()
            whenReadyCallbacks.clear()
            waiting.forEach { it() }
        }
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? =
        mediaSession

    fun getPlayer(): ExoPlayer? = player

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Playback",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Music playback controls"
                setShowBadge(false)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }

    private fun updateNotification(isPlaying: Boolean) {
        val session = mediaSession ?: return
        val currentPlayer = player ?: return
        val metadata = currentPlayer.mediaMetadata

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(metadata.title ?: "Music DJ Studio")
            .setContentText(metadata.artist ?: "")
            .setSmallIcon(applicationInfo.icon)
            .setStyle(MediaStyleNotificationHelper.MediaStyle(session))
            .setOngoing(isPlaying)
            .setOnlyAlertOnce(true)
            .build()

        if (isPlaying) {
            // This is the call that was effectively never happening
            // before - promotes this service to a TRUE foreground
            // service, which is what survives screen lock.
            startForeground(NOTIFICATION_ID, notification)
        } else {
            // Paused (not stopped): keep the notification visible with
            // controls, but release the "foreground lock" itself so
            // Android doesn't treat a merely-paused session as needing
            // the same priority as active playback.
            stopForeground(STOP_FOREGROUND_DETACH)
            try {
                NotificationManagerCompat.from(this).notify(NOTIFICATION_ID, notification)
            } catch (_: SecurityException) {
                // Notification permission revoked at runtime after
                // being granted - fail quietly, playback itself is
                // unaffected, only the visual notification is skipped.
            }
        }
    }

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
