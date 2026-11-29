package com.example.music_dj_studio

object DjNativeEngine {
    init {
        System.loadLibrary("djaudioengine")
    }

    external fun nativeLoadTrack(
        deckIndex: Int,
        pcmData: FloatArray,
        sampleRate: Int,
        channelCount: Int
    ): Boolean

    external fun nativePlayDeck(deckIndex: Int)
    external fun nativePauseDeck(deckIndex: Int)
    external fun nativeSetDeckGain(deckIndex: Int, gain: Float)
    external fun nativeSetCrossfader(position: Float, curve: Int)
    external fun nativeSetDeckRate(deckIndex: Int, rate: Float)
    external fun nativeSeekDeck(deckIndex: Int, seconds: Double)

    /// Per deck, kStateValuesPerDeck (3) doubles: position seconds,
    /// duration seconds, 1.0 if playing.
    external fun nativeGetDeckStates(): DoubleArray
    external fun nativeStop()
}
