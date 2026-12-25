#include "dj_effects.h"

#include <algorithm>
#include <cmath>

namespace {

constexpr float kTwoPi = 6.28318530717959f;

// Smoothing per sample (one-pole): ~5 ms send, ~20 ms amount, ~100 ms echo time.
constexpr float kSendSmooth = 0.0042f;
constexpr float kAmountSmooth = 0.00104f;
constexpr float kDelaySmooth = 0.000208f;
// Changing the effect type fades the wet sound out and back over 2 x 10 ms.
constexpr float kSwapStep = 1.0f / 480.0f;
// The tail counts as gone after this long of true silence (longer than the
// biggest gap between two echoes).
constexpr int64_t kIdleLimit = static_cast<int64_t>(2.5 * DeckEffect::kSampleRate);
constexpr float kIdlePeak = 1e-7f;

constexpr float kEchoDamp = 0.54f;            // ~5 kHz low-pass in the feedback path
constexpr float kReverbInput = 0.03f;
constexpr float kReverbDamp = 0.35f;
constexpr float kFlangerCenterFrames = 144.0f;  // 3 ms
constexpr float kFlangerDepthFrames = 120.0f;   // +- 2.5 ms
constexpr float kFlangerFeedback = 0.5f;

// Freeverb's delay lengths (for 44.1 kHz), scaled to the engine rate below.
constexpr int kCombTuning[8] = {1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617};
constexpr int kAllPassTuning[4] = {556, 441, 341, 225};
constexpr int kStereoSpread = 23;

// Values this small are not sound; flushing them keeps the feedback loops out
// of the slow denormal range.
inline float flush(float x) { return std::fabs(x) < 1e-15f ? 0.0f : x; }

// Transparent up to 1.0, then bends towards 2.0: a runaway feedback loop can
// not blow up.
inline float softLimit(float v) {
    const float a = std::fabs(v);
    if (a <= 1.0f) return v;
    const float over = a - 1.0f;
    return std::copysign(1.0f + over / (1.0f + over), v);
}

size_t scaled(int base) {
    return static_cast<size_t>(std::lround(static_cast<double>(base) * DeckEffect::kSampleRate / 44100.0));
}

float interpolate(const std::vector<float> &line, size_t writePos, float delay) {
    const size_t size = line.size();
    float read = static_cast<float>(writePos) - delay;
    if (read < 0.0f) read += static_cast<float>(size);
    auto i0 = static_cast<size_t>(read);
    const float frac = read - static_cast<float>(i0);
    if (i0 >= size) i0 -= size;
    size_t i1 = i0 + 1;
    if (i1 >= size) i1 = 0;
    return line[i0] + (line[i1] - line[i0]) * frac;
}

}  // namespace

void DeckEffect::allocate() {
    if (mAllocated) return;
    mEchoL.assign(static_cast<size_t>(kEchoMaxSeconds * kSampleRate) + 16, 0.0f);
    mEchoR.assign(mEchoL.size(), 0.0f);
    for (int i = 0; i < 8; ++i) {
        mCombL[i].buffer.assign(scaled(kCombTuning[i]), 0.0f);
        mCombR[i].buffer.assign(scaled(kCombTuning[i] + kStereoSpread), 0.0f);
    }
    for (int i = 0; i < 4; ++i) {
        mAllPassL[i].buffer.assign(scaled(kAllPassTuning[i]), 0.0f);
        mAllPassR[i].buffer.assign(scaled(kAllPassTuning[i] + kStereoSpread), 0.0f);
    }
    mFlangerL.assign(2048, 0.0f);
    mFlangerR.assign(2048, 0.0f);
    mAllocated = true;
}

void DeckEffect::reset() {
    if (!mAllocated) return;
    std::fill(mEchoL.begin(), mEchoL.end(), 0.0f);
    std::fill(mEchoR.begin(), mEchoR.end(), 0.0f);
    mEchoPos = 0;
    mDampL = mDampR = 0.0f;
    for (auto &c : mCombL) { std::fill(c.buffer.begin(), c.buffer.end(), 0.0f); c.pos = 0; c.store = 0.0f; }
    for (auto &c : mCombR) { std::fill(c.buffer.begin(), c.buffer.end(), 0.0f); c.pos = 0; c.store = 0.0f; }
    for (auto &a : mAllPassL) { std::fill(a.buffer.begin(), a.buffer.end(), 0.0f); a.pos = 0; }
    for (auto &a : mAllPassR) { std::fill(a.buffer.begin(), a.buffer.end(), 0.0f); a.pos = 0; }
    std::fill(mFlangerL.begin(), mFlangerL.end(), 0.0f);
    std::fill(mFlangerR.begin(), mFlangerR.end(), 0.0f);
    mFlangerPos = 0;
    mLfoPhase = 0.0f;
}

void DeckEffect::switchTo(int type) {
    reset();
    mType = type;
    mEchoDelay = mEchoTarget;  // a new echo starts at its time, it does not glide there
    // The new effect starts with empty memory while the music is already
    // playing. Fading its input in (instead of starting it with a hard edge)
    // keeps that edge from coming back later as a click - an echo time on.
    mSend = 0.0f;
}

void DeckEffect::updateDerived() {
    switch (mTargetType) {
        case kEcho:
            mEchoTarget = std::clamp(mParam, kEchoMinSeconds, kEchoMaxSeconds) * kSampleRate;
            break;
        case kFlanger:
            mLfoIncrement = 1.0f / (std::clamp(mParam, kFlangerMinSeconds, kFlangerMaxSeconds) * kSampleRate);
            break;
        default:
            break;
    }
}

void DeckEffect::set(int type, float param, float amount, bool enabled) {
    if (type >= 0 && type < kTypeCount) mTargetType = type;
    if (std::isfinite(param)) mParam = param;
    if (std::isfinite(amount)) mAmountTarget = std::clamp(amount, 0.0f, 1.0f);
    const bool wasActive = active();
    mEnabled = enabled;
    if (enabled) {
        allocate();
        mIdleFrames = 0;
    }
    updateDerived();
    if (enabled && !wasActive) {
        // Starting from nothing: begin cleanly at the chosen settings.
        switchTo(mTargetType);
        mSend = 0.0f;
        mAmount = mAmountTarget;
        mSwapGain = 1.0f;
    }
}

bool DeckEffect::active() const {
    return mAllocated && (mEnabled || mSend > 1e-4f || mIdleFrames < kIdleLimit);
}

void DeckEffect::stop() {
    mEnabled = false;
    mSend = 0.0f;
    reset();
    mIdleFrames = kIdleLimit;
}

void DeckEffect::tick(float inL, float inR, float &wetL, float &wetR) {
    switch (mType) {
        case kEcho: {
            mEchoDelay += (mEchoTarget - mEchoDelay) * kDelaySmooth;
            const float feedback = 0.25f + 0.55f * mAmount;
            const float dl = interpolate(mEchoL, mEchoPos, mEchoDelay);
            const float dr = interpolate(mEchoR, mEchoPos, mEchoDelay);
            mDampL = flush(mDampL + kEchoDamp * (dl - mDampL));
            mDampR = flush(mDampR + kEchoDamp * (dr - mDampR));
            mEchoL[mEchoPos] = softLimit(inL + feedback * mDampL);
            mEchoR[mEchoPos] = softLimit(inR + feedback * mDampR);
            if (++mEchoPos >= mEchoL.size()) mEchoPos = 0;
            wetL = dl;
            wetR = dr;
            break;
        }
        case kReverb: {
            const float feedback = 0.70f + 0.23f * std::clamp(mParam, 0.0f, 1.0f);
            const float input = (inL + inR) * kReverbInput;
            float outL = 0.0f, outR = 0.0f;
            for (int i = 0; i < 8; ++i) {
                Comb &l = mCombL[i];
                Comb &r = mCombR[i];
                const float ol = l.buffer[l.pos];
                const float orr = r.buffer[r.pos];
                l.store = flush(ol * (1.0f - kReverbDamp) + l.store * kReverbDamp);
                r.store = flush(orr * (1.0f - kReverbDamp) + r.store * kReverbDamp);
                l.buffer[l.pos] = input + l.store * feedback;
                r.buffer[r.pos] = input + r.store * feedback;
                if (++l.pos >= l.buffer.size()) l.pos = 0;
                if (++r.pos >= r.buffer.size()) r.pos = 0;
                outL += ol;
                outR += orr;
            }
            for (int i = 0; i < 4; ++i) {
                AllPass &l = mAllPassL[i];
                AllPass &r = mAllPassR[i];
                const float bl = l.buffer[l.pos];
                const float br = r.buffer[r.pos];
                l.buffer[l.pos] = outL + bl * 0.5f;
                r.buffer[r.pos] = outR + br * 0.5f;
                outL = -outL + bl;
                outR = -outR + br;
                if (++l.pos >= l.buffer.size()) l.pos = 0;
                if (++r.pos >= r.buffer.size()) r.pos = 0;
            }
            wetL = outL;
            wetR = outR;
            break;
        }
        case kFlanger: {
            mLfoPhase += mLfoIncrement;
            if (mLfoPhase >= 1.0f) mLfoPhase -= 1.0f;
            float phaseR = mLfoPhase + 0.25f;  // the right channel sweeps a quarter turn later
            if (phaseR >= 1.0f) phaseR -= 1.0f;
            const float delayL = kFlangerCenterFrames + kFlangerDepthFrames * std::sin(kTwoPi * mLfoPhase);
            const float delayR = kFlangerCenterFrames + kFlangerDepthFrames * std::sin(kTwoPi * phaseR);
            const float dl = interpolate(mFlangerL, mFlangerPos, delayL);
            const float dr = interpolate(mFlangerR, mFlangerPos, delayR);
            mFlangerL[mFlangerPos] = inL + kFlangerFeedback * flush(dl);
            mFlangerR[mFlangerPos] = inR + kFlangerFeedback * flush(dr);
            if (++mFlangerPos >= mFlangerL.size()) mFlangerPos = 0;
            wetL = dl;
            wetR = dr;
            break;
        }
        default:
            wetL = wetR = 0.0f;
            break;
    }
}

void DeckEffect::process(float *stereo, int32_t frames) {
    if (!active() || frames <= 0) return;
    const float sendTarget = mEnabled ? 1.0f : 0.0f;
    float peak = 0.0f;
    for (int32_t f = 0; f < frames; ++f) {
        mSend += (sendTarget - mSend) * kSendSmooth;
        if (sendTarget == 0.0f && mSend < 1e-5f) mSend = 0.0f;
        mAmount += (mAmountTarget - mAmount) * kAmountSmooth;

        // A new type fades the wet sound out, swaps (clearing the new one), and fades back in.
        if (mType != mTargetType) {
            mSwapGain -= kSwapStep;
            if (mSwapGain <= 0.0f) {
                mSwapGain = 0.0f;
                switchTo(mTargetType);
            }
        } else if (mSwapGain < 1.0f) {
            mSwapGain = std::min(1.0f, mSwapGain + kSwapStep);
        }

        const float inL = stereo[2 * f];
        const float inR = stereo[2 * f + 1];
        float wetL = 0.0f, wetR = 0.0f;
        tick(inL * mSend, inR * mSend, wetL, wetR);
        const float g = mAmount * mSwapGain;
        stereo[2 * f] = inL + wetL * g;
        stereo[2 * f + 1] = inR + wetR * g;
        peak = std::max(peak, std::max(std::fabs(wetL), std::fabs(wetR)) * g);
    }
    if (!mEnabled && mSend == 0.0f && peak < kIdlePeak) {
        mIdleFrames += frames;
        if (mIdleFrames >= kIdleLimit) reset();  // the tail is gone: clear the state, go idle
    } else {
        mIdleFrames = 0;
    }
}
