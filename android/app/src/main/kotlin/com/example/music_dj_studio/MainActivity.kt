package com.example.music_dj_studio

import android.content.ContentUris
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Method Channel name - must match [libraryScannerChannelName] in
/// native_library_scanner.dart exactly.
private const val LIBRARY_SCANNER_CHANNEL = "com.musicdjstudio/library_scanner"

/// Minimum track duration in milliseconds - kept in sync with
/// AppConstants.minTrackDurationSeconds (10s) on the Dart side. Native
/// side filters first as the primary defense; Dart's Isolate parser
/// re-checks as a defense-in-depth backstop.
private const val MIN_DURATION_MS = 10_000

class MainActivity : FlutterActivity() {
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
}
