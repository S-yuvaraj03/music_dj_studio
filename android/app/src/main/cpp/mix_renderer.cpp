#include "mix_renderer.h"

#include <algorithm>
#include <cmath>

namespace mix {
namespace {

// The engine is always driven in pieces of at most this many frames (20 ms),
// cut short only by an event. Fixed, so the output never depends on how the
// caller asks for it.
constexpr uint64_t kSegmentFrames = 960;

uint64_t frameOf(double seconds) {
    return static_cast<uint64_t>(std::llround(std::max(0.0, seconds) * DjMixerCore::kSampleRate));
}

}  // namespace

MixRenderer::MixRenderer(const Plan &plan, TrackSource &source)
        : mPlan(plan), mSource(source) {
    mTotalFrames = frameOf(plan.totalSeconds);
}

bool MixRenderer::applyEvent(const Event &e) {
    switch (e.type) {
        case EventType::kLoad: {
            std::vector<float> pcm;
            if (!mSource.load(e.track, pcm)) {
                mError = "Could not load song " + std::to_string(e.track + 1);
                return false;
            }
            if (!mCore.loadPreparedTrack(e.deck, std::move(pcm), e.startPosition,
                                         /*playNow=*/true, /*analyze=*/false)) {
                mError = "Song " + std::to_string(e.track + 1) + " is not usable audio";
                return false;
            }
            return true;
        }
        case EventType::kPause:
            mCore.pause(e.deck);
            return true;
        case EventType::kSetGain:
            mCore.setGain(e.deck, static_cast<float>(e.value));
            return true;
        case EventType::kSetRate:
            mCore.setRate(e.deck, static_cast<float>(e.value));
            return true;
        case EventType::kSetCrossfader:
            mCore.setCrossfader(static_cast<float>(e.value), e.curve);
            return true;
        case EventType::kSetEqGain:
            mCore.setEqGain(e.deck, e.band, static_cast<float>(e.value));
            return true;
        case EventType::kSetEqKill:
            mCore.setEqKill(e.deck, e.band, e.flag);
            return true;
        case EventType::kSetFilter:
            mCore.setFilter(e.deck, static_cast<float>(e.value));
            return true;
    }
    return true;
}

bool MixRenderer::renderSegment() {
    // Everything scheduled for this exact frame (or earlier) happens first.
    while (mNextEvent < mPlan.events.size() &&
           frameOf(mPlan.events[mNextEvent].time) <= mFrame) {
        if (!applyEvent(mPlan.events[mNextEvent])) return false;
        ++mNextEvent;
    }

    uint64_t segmentEnd = mTotalFrames;
    if (mNextEvent < mPlan.events.size()) {
        segmentEnd = std::min(segmentEnd, frameOf(mPlan.events[mNextEvent].time));
    }
    const uint64_t length = std::min<uint64_t>(segmentEnd > mFrame ? segmentEnd - mFrame : 0,
                                               kSegmentFrames);
    mPendingFrames = static_cast<size_t>(length);
    mPendingUsed = 0;
    if (length == 0) {
        mPending.clear();
        return true;
    }
    mPending.assign(static_cast<size_t>(length) * DjMixerCore::kChannelCount, 0.0f);
    mCore.render(mPending.data(), static_cast<int32_t>(length));
    mFrame += length;
    return true;
}

bool MixRenderer::render(std::vector<float> &out, size_t maxFrames) {
    out.clear();
    out.reserve(maxFrames * DjMixerCore::kChannelCount);
    size_t produced = 0;
    while (produced < maxFrames && mDelivered < mTotalFrames) {
        if (mPendingUsed >= mPendingFrames) {
            if (!renderSegment()) return false;
            if (mPendingFrames == 0) break;  // nothing more to render
        }
        const size_t take = std::min(mPendingFrames - mPendingUsed, maxFrames - produced);
        const float *from = mPending.data() + mPendingUsed * DjMixerCore::kChannelCount;
        out.insert(out.end(), from, from + take * DjMixerCore::kChannelCount);
        mPendingUsed += take;
        produced += take;
        mDelivered += take;
    }
    return true;
}

}  // namespace mix
