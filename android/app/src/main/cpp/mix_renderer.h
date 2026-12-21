#pragma once

#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

#include "dj_mixer_core.h"
#include "mix_plan.h"

namespace mix {

/// Where the renderer gets a song's audio from. It is asked for a song only
/// when the plan needs it, so a long mix never holds more than the two songs
/// on the decks in memory.
class TrackSource {
public:
    virtual ~TrackSource() = default;

    /// Fills [stereoAtEngineRate] with song [trackIndex] as interleaved stereo
    /// at DjMixerCore::kSampleRate. Returns false if it cannot be loaded.
    virtual bool load(int trackIndex, std::vector<float> &stereoAtEngineRate) = 0;
};

/// Runs a Plan on the mixing engine as fast as the CPU allows (not in real
/// time), handing back the mixed audio. It is the SAME engine that plays
/// live - every deck, EQ, filter, crossfader - so a rendered mix sounds like
/// a live one.
///
/// Events are applied on the exact sample they are scheduled for, and the
/// audio is always produced in the same fixed-size pieces, so the result does
/// not depend on how the caller chunks its render() calls.
class MixRenderer {
public:
    MixRenderer(const Plan &plan, TrackSource &source);

    uint64_t totalFrames() const { return mTotalFrames; }
    uint64_t framesRendered() const { return mDelivered; }
    bool done() const { return mDelivered >= mTotalFrames; }

    /// Produces up to [maxFrames] more frames of interleaved stereo into [out]
    /// (replacing its contents). Returns false if a song could not be loaded;
    /// see error(). An empty [out] with a true result means the mix is done.
    bool render(std::vector<float> &out, size_t maxFrames);

    const std::string &error() const { return mError; }

private:
    bool applyEvent(const Event &e);
    bool renderSegment();

    DjMixerCore mCore;
    Plan mPlan;
    TrackSource &mSource;
    uint64_t mTotalFrames = 0;
    uint64_t mFrame = 0;      // frames the engine has produced
    uint64_t mDelivered = 0;  // frames handed to the caller
    size_t mNextEvent = 0;
    std::vector<float> mPending;
    size_t mPendingFrames = 0;
    size_t mPendingUsed = 0;
    std::string mError;
};

}  // namespace mix
