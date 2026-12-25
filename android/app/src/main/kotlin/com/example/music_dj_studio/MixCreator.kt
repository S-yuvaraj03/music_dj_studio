package com.example.music_dj_studio

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.SystemClock
import android.provider.MediaStore
import java.io.File
import java.io.IOException
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/// What the user asked for: the songs in mix order and how to join them.
/// [style]: 0 crossfade, 1 bass swap, 2 filter sweep (same order as the
/// native TransitionStyle and Dart's MixTransitionStyle).
class MixRequest(
    val paths: List<String>,
    val titles: List<String>,
    val style: Int,
    val transitionSeconds: Double,
    val beatMatch: Boolean,
    /// Manual trim per song in seconds; negative = none chosen.
    val trimStarts: List<Double>,
    val trimEnds: List<Double>,
    /// Level the songs' loudness.
    val normalize: Boolean,
    /// Cut silence from the start and end of songs that have no manual trim.
    val autoTrim: Boolean
)

/// Makes one mix on a background thread:
///   1. decodes every song once to measure its tempo,
///   2. renders the mix into a WAV file, decoding each song again only when
///      the native renderer asks for it (so at most two songs are in memory),
///   3. saves the file into the phone's Music folder.
/// Progress and the final outcome go to [publish] as maps (stage, progress,
/// detail ...) - the caller forwards them to Dart.
class MixCreator(
    private val context: Context,
    private val publish: (Map<String, Any?>) -> Unit
) {
    @Volatile private var running = false
    @Volatile private var cancelRequested = false

    /// Starts the mix. False if one is already being made.
    @Synchronized
    fun start(request: MixRequest): Boolean {
        if (running) return false
        running = true
        cancelRequested = false
        Thread({ run(request) }, "MixCreator").start()
        return true
    }

    fun cancel() {
        cancelRequested = true
    }

    private class MixFailure(message: String) : Exception(message)
    private class MixCancelled : Exception()

    private fun report(stage: String, progress: Double, detail: String) {
        publish(mapOf("stage" to stage, "progress" to progress, "detail" to detail))
    }

    private fun checkCancelled() {
        if (cancelRequested) throw MixCancelled()
    }

    private fun run(request: MixRequest) {
        val cache = File(context.cacheDir, "mix_${System.currentTimeMillis()}.wav")
        var handle = 0L
        // Cleans up, THEN tells Dart: it may start the next mix the moment it hears.
        fun finish(event: Map<String, Any?>) {
            if (handle != 0L) {
                MixNative.nativeMixEnd(handle)
                handle = 0L
            }
            cache.delete()
            running = false
            publish(event)
        }
        try {
            val count = request.paths.size
            if (count < 2 || request.titles.size != count ||
                request.trimStarts.size != count || request.trimEnds.size != count
            ) {
                throw MixFailure("A mix needs at least two songs")
            }

            val infos = analyseSongs(request)
            checkCancelled()

            handle = MixNative.nativeMixBegin(
                infos, request.style, request.transitionSeconds, request.beatMatch,
                request.normalize, request.autoTrim, cache.absolutePath
            )
            if (handle == 0L) throw MixFailure("The mix could not be started")
            renderMix(handle, request)

            val totalSeconds = MixNative.nativeMixInfo(handle)[2]
            MixNative.nativeMixEnd(handle)  // closes the file
            handle = 0L

            checkCancelled()
            report("saving", SAVE_FROM, "Saving to your Music folder")
            val displayName = "Mix ${SimpleDateFormat("yyyy-MM-dd HH.mm", Locale.US).format(Date())}.wav"
            val sizeBytes = cache.length()
            val uri = saveToMusic(cache, displayName)
            finish(
                mapOf(
                    "stage" to "done",
                    "progress" to 1.0,
                    "detail" to "Done",
                    "displayName" to displayName,
                    "uri" to uri,
                    "sizeBytes" to sizeBytes,
                    "durationSeconds" to totalSeconds
                )
            )
        } catch (e: MixCancelled) {
            if (handle != 0L) MixNative.nativeMixAbort(handle)
            finish(mapOf("stage" to "cancelled", "progress" to 0.0, "detail" to "Cancelled"))
        } catch (e: MixFailure) {
            finish(failed(e.message ?: "The mix could not be made"))
        } catch (e: OutOfMemoryError) {
            finish(failed("Not enough memory to mix these songs. Try shorter songs or fewer of them."))
        } catch (e: Exception) {
            finish(failed("Something went wrong while making the mix: ${e.message}"))
        }
    }

    private fun failed(message: String): Map<String, Any?> =
        mapOf("stage" to "failed", "progress" to 0.0, "detail" to "Failed", "message" to message)

    /// Pass 1: what the planner needs to know about every song - tempo, first
    /// beat, loudness, where the sound really starts and ends (8 numbers),
    /// plus the manual trim the user chose (2 more).
    private fun analyseSongs(request: MixRequest): DoubleArray {
        val count = request.paths.size
        val infos = DoubleArray(count * SONG_NUMBERS)
        for (i in 0 until count) {
            checkCancelled()
            report("analyzing", ANALYZE_SHARE * i / count, "Analyzing song ${i + 1} of $count")
            val decoded = AudioDecoder.decode(request.paths[i])
                ?: throw MixFailure("Could not read \"${request.titles[i]}\"")
            val analysis = MixNative.nativeAnalyzeSong(
                decoded.pcmFloatData, decoded.sampleRate, decoded.channelCount
            )
            if (analysis[0] <= 0.0) throw MixFailure("\"${request.titles[i]}\" has no usable audio")
            System.arraycopy(analysis, 0, infos, i * SONG_NUMBERS, ANALYSIS_NUMBERS)
            infos[i * SONG_NUMBERS + ANALYSIS_NUMBERS] = request.trimStarts[i]
            infos[i * SONG_NUMBERS + ANALYSIS_NUMBERS + 1] = request.trimEnds[i]
        }
        return infos
    }

    /// Pass 2: runs the native renderer a second at a time. When it needs a
    /// song, decodes it and hands it over.
    private fun renderMix(handle: Long, request: MixRequest) {
        var lastReport = 0L
        while (true) {
            checkCancelled()
            when (MixNative.nativeMixStep(handle)) {
                MixNative.STATUS_RUNNING -> {}
                MixNative.STATUS_NEEDS_SONG -> {
                    val index = MixNative.nativeMixInfo(handle)[1].toInt()
                    if (index < 0 || index >= request.paths.size) {
                        throw MixFailure("The mix asked for a song that does not exist")
                    }
                    report(
                        "rendering",
                        ANALYZE_SHARE + RENDER_SHARE * MixNative.nativeMixInfo(handle)[0],
                        "Loading song ${index + 1} of ${request.paths.size}"
                    )
                    val decoded = AudioDecoder.decode(request.paths[index])
                        ?: throw MixFailure("Could not read \"${request.titles[index]}\"")
                    if (!MixNative.nativeMixProvideSong(
                            handle, index, decoded.pcmFloatData, decoded.sampleRate, decoded.channelCount
                        )
                    ) {
                        throw MixFailure("\"${request.titles[index]}\" has no usable audio")
                    }
                }
                MixNative.STATUS_DONE -> return
                else -> throw MixFailure(MixNative.nativeMixError(handle))
            }
            val now = SystemClock.elapsedRealtime()
            if (now - lastReport >= REPORT_INTERVAL_MS) {
                lastReport = now
                val progress = MixNative.nativeMixInfo(handle)[0]
                report(
                    "rendering",
                    ANALYZE_SHARE + RENDER_SHARE * progress,
                    "Mixing  ${(progress * 100).toInt()}%"
                )
            }
        }
    }

    /// Puts the finished WAV where the user (and every music app) can find it:
    /// Music/Music DJ Studio. Returns the file's content URI (or path on old phones).
    private fun saveToMusic(source: File, displayName: String): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = context.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, displayName)
                put(MediaStore.Audio.Media.TITLE, displayName.removeSuffix(".wav"))
                put(MediaStore.Audio.Media.MIME_TYPE, "audio/x-wav")
                put(MediaStore.Audio.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MUSIC}/Music DJ Studio")
                put(MediaStore.Audio.Media.ARTIST, "Music DJ Studio")
                put(MediaStore.Audio.Media.ALBUM, "Mixes")
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw MixFailure("Could not create the file in your Music folder")
            try {
                val output = resolver.openOutputStream(uri) ?: throw IOException("no output stream")
                output.use { out -> source.inputStream().use { it.copyTo(out, 64 * 1024) } }
                val ready = ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }
                resolver.update(uri, ready, null, null)
                return uri.toString()
            } catch (e: Exception) {
                resolver.delete(uri, null, null)  // no half-written file left in the library
                throw MixFailure("Could not save the mix (is the phone out of space?)")
            }
        }
        // Android 9 and older: the app's own music folder, then ask the media scanner.
        val dir = context.getExternalFilesDir(Environment.DIRECTORY_MUSIC)
            ?: throw MixFailure("There is no storage to save the mix to")
        try {
            dir.mkdirs()
            val target = File(dir, displayName)
            source.copyTo(target, overwrite = true)
            MediaScannerConnection.scanFile(context, arrayOf(target.absolutePath), arrayOf("audio/x-wav"), null)
            return target.absolutePath
        } catch (e: Exception) {
            throw MixFailure("Could not save the mix (is the phone out of space?)")
        }
    }

    private companion object {
        // How the bar is shared out: analysing 15%, mixing 75%, saving 10%.
        const val ANALYZE_SHARE = 0.15
        const val RENDER_SHARE = 0.75
        const val SAVE_FROM = 0.90
        const val REPORT_INTERVAL_MS = 100L

        // Numbers per song: 8 from the analysis + manual trim start and end.
        const val ANALYSIS_NUMBERS = 8
        const val SONG_NUMBERS = ANALYSIS_NUMBERS + 2
    }
}
