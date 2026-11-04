#include "dj_audio_engine.h"

#include <android/log.h>
#include <cstring>
#include <algorithm>
#include <cmath>

#define LOG_TAG "DjAudioEngine"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)

std::vector<float> DjAudioEngine::resampleToEngineRate(
        const float *src, size_t sampleCount, int32_t srcChannels,
        int32_t srcRate) {
    const size_t srcFrames = sampleCount / srcChannels;
    const double ratio = static_cast<double>(srcRate) / kEngineSampleRate;
    const size_t targetFrames =
            static_cast<size_t>(static_cast<double>(srcFrames) / ratio);

    std::vector<float> out(targetFrames * kEngineChannelCount);

    for (size_t i = 0; i < targetFrames; ++i) {
        const double srcPosition = static_cast<double>(i) * ratio;
        const auto srcIndex = static_cast<size_t>(srcPosition);
        const double frac = srcPosition - static_cast<double>(srcIndex);
        const size_t nextIndex = std::min(srcIndex + 1, srcFrames - 1);

        for (int ch = 0; ch < kEngineChannelCount; ++ch) {
            const int srcCh = (srcChannels == 1) ? 0 : ch;
            const float a = src[srcIndex * srcChannels + srcCh];
            const float b = src[nextIndex * srcChannels + srcCh];
            out[i * kEngineChannelCount + ch] =
                    static_cast<float>(a + (b - a) * frac);
        }
    }

    return out;
}

bool DjAudioEngine::ensureStreamOpen() {
    if (mStream) return true;

    oboe::AudioStreamBuilder builder;
    builder.setDirection(oboe::Direction::Output)
            ->setPerformanceMode(oboe::PerformanceMode::LowLatency)
            ->setSharingMode(oboe::SharingMode::Exclusive)
            ->setFormat(oboe::AudioFormat::Float)
            ->setChannelCount(kEngineChannelCount)
            ->setSampleRate(kEngineSampleRate)
            ->setCallback(this);

    oboe::Result openResult = builder.openStream(mStream);
    if (openResult != oboe::Result::OK) {
        LOGE("Failed to open shared stream: %s", oboe::convertToText(openResult));
        return false;
    }

    oboe::Result startResult = mStream->requestStart();
    if (startResult != oboe::Result::OK) {
        LOGE("Failed to start shared stream: %s", oboe::convertToText(startResult));
        mStream->close();
        mStream.reset();
        return false;
    }

    return true;
}

bool DjAudioEngine::loadTrack(int deckIndex, const float *pcmData,
                               size_t sampleCount, int32_t sourceSampleRate,
                               int32_t channelCount) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return false;

    std::vector<float> resampled = resampleToEngineRate(
            pcmData, sampleCount, channelCount, sourceSampleRate);

    std::lock_guard<std::mutex> lock(mMutex);

    if (!ensureStreamOpen()) return false;

    Deck &deck = mDecks[deckIndex];
    deck.buffer = std::move(resampled);
    deck.readFrame = 0;
    deck.isPlaying = true;
    // Start at the correct gain immediately - no fade-in on a fresh track.
    deck.appliedGain = deck.targetGain();

    LOGI("Deck %d loaded: %zu frames @ engine rate %d Hz (source was %d Hz, %d ch)",
         deckIndex, deck.totalFrames(), kEngineSampleRate, sourceSampleRate, channelCount);
    return true;
}

void DjAudioEngine::play(int deckIndex) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].isPlaying = true;
}

void DjAudioEngine::pause(int deckIndex) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].isPlaying = false;
}

void DjAudioEngine::setGain(int deckIndex, float gain) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].channelGain = std::clamp(gain, 0.0f, 1.0f);
}

void DjAudioEngine::computeCrossfaderGains(float position, int curve,
                                            float &gainA, float &gainB) {
    const float p = std::clamp(position, 0.0f, 1.0f);
    const float halfPi = 1.57079632679f;

    switch (curve) {
        case kCurveEqualPower:
            gainA = std::cos(p * halfPi);
            gainB = std::sin(p * halfPi);
            break;
        case kCurveFullCenter:
            gainA = std::min(1.0f, 2.0f * (1.0f - p));
            gainB = std::min(1.0f, 2.0f * p);
            break;
        case kCurveLinear:
        default:
            gainA = 1.0f - p;
            gainB = p;
            break;
    }
}

void DjAudioEngine::setCrossfader(float position, int curve) {
    float gainA = 1.0f;
    float gainB = 1.0f;
    computeCrossfaderGains(position, curve, gainA, gainB);

    // One lock for both decks - the audio callback sees either the old
    // mix or the new mix, never a half-applied one.
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[0].crossfaderGain = gainA;
    mDecks[1].crossfaderGain = gainB;
}

void DjAudioEngine::stopAll() {
    std::lock_guard<std::mutex> lock(mMutex);
    for (auto &deck : mDecks) {
        deck.isPlaying = false;
        deck.buffer.clear();
        deck.readFrame = 0;
    }
    if (mStream) {
        mStream->requestStop();
        mStream->close();
        mStream.reset();
    }
    LOGI("DJ audio engine stopped (both decks)");
}

oboe::DataCallbackResult DjAudioEngine::onAudioReady(
        oboe::AudioStream *audioStream,
        void *audioData,
        int32_t numFrames) {
    auto *out = static_cast<float *>(audioData);
    std::memset(out, 0, sizeof(float) * numFrames * kEngineChannelCount);

    std::lock_guard<std::mutex> lock(mMutex);

    for (auto &deck : mDecks) {
        const float targetGain = deck.targetGain();

        if (!deck.isPlaying) {
            // Keep tracking the target while paused, so resuming starts
            // at the right level instead of ramping from a stale one.
            deck.appliedGain = targetGain;
            continue;
        }

        const size_t total = deck.totalFrames();
        size_t pos = deck.readFrame;

        // Linear gain ramp across this block: from last block's gain to
        // this block's target. This is the "smooth interpolation" - a
        // slider drag becomes a continuous curve instead of per-block
        // steps (which are audible as zipper noise).
        const float gainStep =
                (targetGain - deck.appliedGain) / static_cast<float>(numFrames);
        float gain = deck.appliedGain;

        for (int32_t f = 0; f < numFrames && pos < total; ++f, ++pos) {
            gain += gainStep;
            out[f * kEngineChannelCount] += deck.buffer[pos * kEngineChannelCount] * gain;
            out[f * kEngineChannelCount + 1] += deck.buffer[pos * kEngineChannelCount + 1] * gain;
        }
        deck.appliedGain = targetGain;

        if (pos >= total) {
            deck.isPlaying = false;
            LOGI("Deck finished playback");
        }
        deck.readFrame = pos;
    }

    const int32_t totalSamples = numFrames * kEngineChannelCount;
    for (int32_t i = 0; i < totalSamples; ++i) {
        out[i] = std::clamp(out[i], -1.0f, 1.0f);
    }

    return oboe::DataCallbackResult::Continue;
}
