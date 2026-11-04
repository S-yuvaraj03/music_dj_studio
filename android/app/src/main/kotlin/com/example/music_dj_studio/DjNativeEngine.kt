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
    external fun nativeStop()
}
