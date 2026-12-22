package com.example.music_dj_studio

/// JNI bindings for the Mix Creator's native job (see mix_job.h). Separate
/// from [DjNativeEngine]: a mix job renders into a file and has nothing to do
/// with the live decks.
object MixNative {
    init {
        System.loadLibrary("djaudioengine")
    }

    /// Status codes of [nativeMixStep] - must match jni_bridge.cpp.
    const val STATUS_RUNNING = 0
    const val STATUS_NEEDS_SONG = 1
    const val STATUS_DONE = 2
    const val STATUS_FAILED = 3

    /// [duration seconds, bpm (0 = unknown), confidence 0..1, first beat seconds];
    /// all zero when the audio cannot be used.
    external fun nativeAnalyzeSong(
        pcmData: FloatArray,
        sampleRate: Int,
        channelCount: Int
    ): DoubleArray

    /// [songs]: 4 numbers per song (duration, bpm, confidence, first beat) in
    /// mix order. [style]: 0 crossfade, 1 bass swap, 2 filter sweep. Returns a
    /// handle to pass to the other calls - release it with [nativeMixEnd].
    external fun nativeMixBegin(
        songs: DoubleArray,
        style: Int,
        transitionSeconds: Double,
        beatMatch: Boolean,
        wavPath: String
    ): Long

    external fun nativeMixProvideSong(
        handle: Long,
        index: Int,
        pcmData: FloatArray,
        sampleRate: Int,
        channelCount: Int
    ): Boolean

    /// Renders about a second more. One of the STATUS_ codes.
    external fun nativeMixStep(handle: Long): Int

    /// [progress 0..1, song the job is waiting for (-1 = none), total seconds].
    external fun nativeMixInfo(handle: Long): DoubleArray
    external fun nativeMixError(handle: Long): String
    external fun nativeMixAbort(handle: Long)
    external fun nativeMixEnd(handle: Long)
}
