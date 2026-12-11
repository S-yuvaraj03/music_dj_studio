#include "dj_audio_engine.h"

#include "dj_log.h"

bool DjAudioEngine::ensureStreamOpen() {
    if (mStream) return true;

    oboe::AudioStreamBuilder builder;
    builder.setDirection(oboe::Direction::Output)
            ->setPerformanceMode(oboe::PerformanceMode::LowLatency)
            ->setSharingMode(oboe::SharingMode::Exclusive)
            ->setFormat(oboe::AudioFormat::Float)
            ->setChannelCount(DjMixerCore::kChannelCount)
            ->setSampleRate(DjMixerCore::kSampleRate)
            ->setCallback(this);

    oboe::Result openResult = builder.openStream(mStream);
    if (openResult != oboe::Result::OK) {
        DJ_LOGE("Failed to open shared stream: %s", oboe::convertToText(openResult));
        return false;
    }

    oboe::Result startResult = mStream->requestStart();
    if (startResult != oboe::Result::OK) {
        DJ_LOGE("Failed to start shared stream: %s", oboe::convertToText(startResult));
        mStream->close();
        mStream.reset();
        return false;
    }

    return true;
}

bool DjAudioEngine::loadTrack(int deckIndex, const float *pcmData,
                              size_t sampleCount, int32_t sourceSampleRate,
                              int32_t channelCount) {
    {
        std::lock_guard<std::mutex> lock(mStreamMutex);
        if (!ensureStreamOpen()) return false;
    }
    // Resampling happens inside the core, outside its lock - the stream
    // keeps rendering (silence, or the other deck) meanwhile.
    return mCore.loadTrack(deckIndex, pcmData, sampleCount, sourceSampleRate,
                           channelCount);
}

bool DjAudioEngine::prepareSfx() {
    {
        std::lock_guard<std::mutex> lock(mStreamMutex);
        if (!ensureStreamOpen()) return false;
    }
    mCore.prepareSfxPads();
    return true;
}

void DjAudioEngine::stopAll() {
    std::shared_ptr<oboe::AudioStream> stream;
    {
        std::lock_guard<std::mutex> lock(mStreamMutex);
        stream = std::move(mStream);
        mStream.reset();
    }
    if (stream) {
        // Closed WITHOUT holding any lock the audio callback needs:
        // close() can wait for an in-flight callback to finish, and the
        // callback takes the core's mutex. (Until this split, stopAll()
        // held that same mutex across close() - a freeze waiting to
        // happen.)
        stream->requestStop();
        stream->close();
    }
    mCore.stopAll();
    DJ_LOGI("DJ audio engine stopped (both decks)");
}

oboe::DataCallbackResult DjAudioEngine::onAudioReady(
        oboe::AudioStream *audioStream,
        void *audioData,
        int32_t numFrames) {
    mCore.render(static_cast<float *>(audioData), numFrames);
    return oboe::DataCallbackResult::Continue;
}
