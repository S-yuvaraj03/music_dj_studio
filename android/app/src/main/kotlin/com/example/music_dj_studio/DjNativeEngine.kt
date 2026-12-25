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

    /// Tempo analysis of the track on [deckIndex], computed when it loaded:
    /// [bpm (0 = unknown), confidence 0..1, first beat in seconds].
    external fun nativeGetTrackAnalysis(deckIndex: Int): DoubleArray

    /// Play a deck backwards (true) or forwards (false).
    external fun nativeSetDeckReverse(deckIndex: Int, reversed: Boolean)

    /// Turntable-style stop over [seconds].
    external fun nativeBrakeDeck(deckIndex: Int, seconds: Float)

    /// Fast rewind winding down over [seconds], then back to normal play.
    external fun nativeBackspinDeck(deckIndex: Int, seconds: Float)

    /// Opens the audio output and synthesizes the sound-effect pads. Takes
    /// tens of milliseconds - call off the main thread. False if the output
    /// could not be opened.
    external fun nativePrepareSfx(): Boolean

    external fun nativeTriggerSfxPad(padIndex: Int)
    external fun nativeStopSfx()
    external fun nativeSetSfxGain(gain: Float)

    /// Per-deck EQ: band 0 = low, 1 = mid, 2 = high.
    external fun nativeSetEqGain(deckIndex: Int, band: Int, gainDb: Float)
    external fun nativeSetEqKill(deckIndex: Int, band: Int, kill: Boolean)

    /// Sweep filter: -1 = low-pass, 0 = off, +1 = high-pass.
    external fun nativeSetDeckFilter(deckIndex: Int, value: Float)

    /// Eject: takes the song off the deck and gives its memory back.
    external fun nativeUnloadTrack(deckIndex: Int)

    /// The deck's send effect. [type]: 0 echo, 1 reverb, 2 flanger. [param]: the
    /// echo time in seconds, the reverb room size 0..1, or the flanger's seconds
    /// per sweep. [amount] 0..1. Switching it off lets the echoes ring out.
    external fun nativeSetEffect(
        deckIndex: Int,
        type: Int,
        param: Float,
        amount: Float,
        enabled: Boolean
    )

    /// Loop [lengthSeconds] of the track from [startSeconds] (track time).
    external fun nativeSetDeckLoop(deckIndex: Int, startSeconds: Double, lengthSeconds: Double)
    external fun nativeClearDeckLoop(deckIndex: Int)

    /// The shape of the track on [deckIndex] for drawing: interleaved
    /// [peak, rms] per 20 ms bucket. Empty for an empty deck.
    external fun nativeGetWaveform(deckIndex: Int): FloatArray

    /// Peak levels for the meters: [deck A L, R, deck B L, R, master L, R,
    /// clip flag]. Deck levels are after EQ / volume / crossfader; the master
    /// is before the limiter, so it can exceed 1.0.
    external fun nativeGetLevels(): DoubleArray
    external fun nativeStop()
}
