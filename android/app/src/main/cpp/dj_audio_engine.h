#pragma once

#include <oboe/Oboe.h>
#include <memory>
#include <vector>
#include <mutex>
#include <atomic>
#include <array>

class DjAudioEngine : public oboe::AudioStreamCallback {
public:
    static constexpr int kDeckCount = 2;

    // Crossfader curve IDs - must match CrossfaderCurve.nativeId in Dart
    // (lib/features/dj_studio/domain/entities/crossfader_curve.dart).
    static constexpr int kCurveLinear = 0;
    static constexpr int kCurveEqualPower = 1;
    static constexpr int kCurveFullCenter = 2;

    bool loadTrack(int deckIndex, const float *pcmData, size_t sampleCount,
                    int32_t sourceSampleRate, int32_t channelCount);

    void play(int deckIndex);
    void pause(int deckIndex);
    /// Per-deck channel volume (0..1), multiplied with the crossfader
    /// gain. Changes are smoothed inside the audio callback.
    void setGain(int deckIndex, float gain);

    /// [position]: 0.0 = all Deck A, 1.0 = all Deck B. Sets both decks'
    /// crossfader gains under ONE lock, so the audio thread can never
    /// observe a half-updated mix (A moved, B not yet).
    void setCrossfader(float position, int curve);

    void stopAll();

    oboe::DataCallbackResult onAudioReady(
            oboe::AudioStream *audioStream,
            void *audioData,
            int32_t numFrames) override;

private:
    static constexpr int32_t kEngineSampleRate = 48000;
    static constexpr int32_t kEngineChannelCount = 2;

    struct Deck {
        std::vector<float> buffer;
        size_t readFrame = 0;
        bool isPlaying = false;

        // Final volume = channelGain * crossfaderGain. appliedGain is
        // what the audio callback actually used last block; it ramps
        // toward the target each block, so slider moves never "step".
        float channelGain = 1.0f;
        float crossfaderGain = 1.0f;
        float appliedGain = 1.0f;

        size_t totalFrames() const { return buffer.size() / 2; }
        float targetGain() const { return channelGain * crossfaderGain; }
    };

    std::shared_ptr<oboe::AudioStream> mStream;
    std::mutex mMutex;
    std::array<Deck, kDeckCount> mDecks;

    bool ensureStreamOpen();
    static void computeCrossfaderGains(float position, int curve,
                                        float &gainA, float &gainB);
    static std::vector<float> resampleToEngineRate(
            const float *src, size_t sampleCount, int32_t srcChannels,
            int32_t srcRate);
};
