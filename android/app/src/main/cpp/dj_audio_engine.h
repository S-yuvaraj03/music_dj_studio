#pragma once

#include <oboe/Oboe.h>

#include <memory>
#include <mutex>

#include "dj_mixer_core.h"

/// The Android "shell" around DjMixerCore: owns the Oboe output stream
/// and feeds the core's render() from the audio callback. Everything
/// musical lives in the core - this class only deals with the stream.
///
/// The public API (names, signatures, constants) is exactly what the JNI
/// bridge has always called, so jni_bridge.cpp, Kotlin and Dart are
/// untouched by the core/shell split.
class DjAudioEngine : public oboe::AudioStreamCallback {
public:
    static constexpr int kDeckCount = DjMixerCore::kDeckCount;
    static constexpr int kStateValuesPerDeck = DjMixerCore::kStateValuesPerDeck;
    static constexpr int kCurveLinear = DjMixerCore::kCurveLinear;
    static constexpr int kCurveEqualPower = DjMixerCore::kCurveEqualPower;
    static constexpr int kCurveFullCenter = DjMixerCore::kCurveFullCenter;

    /// Opens the shared output stream if needed, then loads the track
    /// into the core. Returns false if the stream could not open or the
    /// track was rejected.
    bool loadTrack(int deckIndex, const float *pcmData, size_t sampleCount,
                   int32_t sourceSampleRate, int32_t channelCount);

    void play(int deckIndex) { mCore.play(deckIndex); }
    void pause(int deckIndex) { mCore.pause(deckIndex); }
    void seek(int deckIndex, double positionSeconds) { mCore.seek(deckIndex, positionSeconds); }
    void setGain(int deckIndex, float gain) { mCore.setGain(deckIndex, gain); }
    void setRate(int deckIndex, float rate) { mCore.setRate(deckIndex, rate); }
    void setCrossfader(float position, int curve) { mCore.setCrossfader(position, curve); }
    void setReverse(int deckIndex, bool reversed) { mCore.setReverse(deckIndex, reversed); }
    void brake(int deckIndex, float seconds) { mCore.brake(deckIndex, seconds); }
    void backspin(int deckIndex, float seconds) { mCore.backspin(deckIndex, seconds); }

    /// Opens the output stream (so the first pad tap has no start-up delay)
    /// and synthesizes the pad sounds. Takes tens of milliseconds: call it
    /// from a background thread. Returns false if the stream cannot open.
    bool prepareSfx();
    void triggerSfxPad(int padIndex) { mCore.triggerSfxPad(padIndex); }
    void stopSfx() { mCore.stopSfx(); }
    void setSfxGain(float gain) { mCore.setSfxGain(gain); }
    void setEqGain(int deckIndex, int band, float gainDb) { mCore.setEqGain(deckIndex, band, gainDb); }
    void setEqKill(int deckIndex, int band, bool kill) { mCore.setEqKill(deckIndex, band, kill); }
    void setFilter(int deckIndex, float value) { mCore.setFilter(deckIndex, value); }
    void setEffect(int deckIndex, int type, float param, float amount, bool enabled) { mCore.setEffect(deckIndex, type, param, amount, enabled); }
    void unloadTrack(int deckIndex) { mCore.unloadTrack(deckIndex); }
    void setLoop(int deckIndex, double startSeconds, double lengthSeconds) { mCore.setLoop(deckIndex, startSeconds, lengthSeconds); }
    void clearLoop(int deckIndex) { mCore.clearLoop(deckIndex); }
    std::vector<float> getWaveform(int deckIndex) { return mCore.getWaveform(deckIndex); }
    void getLevels(double *out) { mCore.getLevels(out); }
    void getDeckStates(double *out) { mCore.getDeckStates(out); }
    void getTrackAnalysis(int deckIndex, double *out) { mCore.getTrackAnalysis(deckIndex, out); }

    /// Closes the stream, then empties both decks.
    void stopAll();

    oboe::DataCallbackResult onAudioReady(
            oboe::AudioStream *audioStream,
            void *audioData,
            int32_t numFrames) override;

private:
    bool ensureStreamOpen();  // caller holds mStreamMutex

    DjMixerCore mCore;
    std::shared_ptr<oboe::AudioStream> mStream;
    std::mutex mStreamMutex;  // guards mStream only
};
