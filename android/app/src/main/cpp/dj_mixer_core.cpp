#include "dj_mixer_core.h"

#include <algorithm>
#include <cmath>
#include <cstring>

#include "dj_log.h"

std::vector<float> DjMixerCore::resampleToEngineRate(
        const float *src, size_t sampleCount, int32_t srcChannels,
        int32_t srcRate) {
    const size_t srcFrames = sampleCount / static_cast<size_t>(srcChannels);
    const double ratio = static_cast<double>(srcRate) / kSampleRate;
    const size_t targetFrames =
            static_cast<size_t>(static_cast<double>(srcFrames) / ratio);

    std::vector<float> out(targetFrames * kChannelCount);

    // Linear-interpolation resampling - simple and cheap, at the cost of
    // some high-frequency aliasing versus a proper bandlimited
    // (windowed-sinc) resampler. Acceptable for a DJ mixing context;
    // flagged here as the known quality ceiling of this approach.
    for (size_t i = 0; i < targetFrames; ++i) {
        const double srcPosition = static_cast<double>(i) * ratio;
        const auto srcIndex = static_cast<size_t>(srcPosition);
        const double frac = srcPosition - static_cast<double>(srcIndex);
        const size_t nextIndex = std::min(srcIndex + 1, srcFrames - 1);

        for (int ch = 0; ch < kChannelCount; ++ch) {
            // Mono sources duplicate to both output channels; stereo+
            // sources just read their own first two channels.
            const int srcCh = (srcChannels == 1) ? 0 : ch;
            const float a = src[srcIndex * srcChannels + srcCh];
            const float b = src[nextIndex * srcChannels + srcCh];
            out[i * kChannelCount + ch] = static_cast<float>(a + (b - a) * frac);
        }
    }

    return out;
}

bool DjMixerCore::loadTrack(int deckIndex, const float *pcmData,
                            size_t sampleCount, int32_t sourceSampleRate,
                            int32_t channelCount) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return false;
    // The resampler divides by these - reject anything it cannot handle
    // instead of crashing on a corrupt or empty decode.
    if (pcmData == nullptr || sourceSampleRate <= 0 || channelCount <= 0 ||
        sampleCount < static_cast<size_t>(channelCount)) {
        return false;
    }

    // Resample OUTSIDE the lock: it is the slow part, and the audio
    // thread must not wait for it.
    std::vector<float> resampled = resampleToEngineRate(
            pcmData, sampleCount, channelCount, sourceSampleRate);

    // Tempo analysis and waveform happen inside, also outside the lock.
    const bool loaded = loadPreparedTrack(deckIndex, std::move(resampled), 0.0, true, true);
    if (loaded) {
        DJ_LOGI("Deck %d: source was %d Hz, %d ch", deckIndex, sourceSampleRate, channelCount);
    }
    return loaded;
}

bool DjMixerCore::loadPreparedTrack(int deckIndex, std::vector<float> &&stereo,
                                    double startSeconds, bool playNow, bool analyze) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return false;
    if (stereo.size() < static_cast<size_t>(kChannelCount) ||
        stereo.size() % static_cast<size_t>(kChannelCount) != 0) {
        return false;
    }
    if (!std::isfinite(startSeconds)) return false;

    const size_t frames = stereo.size() / kChannelCount;

    // Tempo analysis - costs roughly 20 ms per 40 s of audio, so callers
    // should be on a background thread (they are: see MainActivity.kt) -
    // and the waveform for the screen, one cheap pass. Both outside the lock.
    BpmResult analysis;
    std::vector<float> waveform;
    if (analyze) {
        analysis = detectBpm(stereo.data(), frames, kSampleRate);
        waveform = computeWaveform(stereo.data(), frames, kSampleRate,
                                   kWaveformBucketsPerSecond);
    }

    // Where playback begins (stay 2 frames inside the track: interpolation
    // needs frame idx+1).
    const double lastFrame = frames >= 2 ? static_cast<double>(frames - 2) : 0.0;
    const double startFrame = std::clamp(startSeconds * kSampleRate, 0.0, lastFrame);

    std::lock_guard<std::mutex> lock(mMutex);
    Deck &deck = mDecks[deckIndex];
    deck.buffer = std::move(stereo);
    deck.readPosition = startFrame;
    deck.isPlaying = playNow;
    // Start at the correct gain and speed immediately - no fade-in or
    // pitch glide on a fresh track. (A deck that is loaded paused is silent
    // until play() fades it in.)
    deck.appliedGain = deck.targetGain();
    deck.appliedRate = deck.targetRate;
    deck.appliedTransport = playNow ? 1.0f : 0.0f;
    deck.seekTarget = -1.0;
    deck.analysis = analysis;
    deck.waveform = std::move(waveform);
    deck.loopActive = false;
    // A new track starts with the EQ / filter chain out of the path; the
    // knob settings themselves are kept.
    deck.fx.engaged = false;
    deck.fx.wet = 0.0f;
    deck.fx.filterWasOn = false;
    deck.reverse = false;
    deck.glide = Deck::Glide::None;
    deck.backspinDecelerating = false;
    deck.slew = kSlewNormal;

    DJ_LOGI("Deck %d loaded: %zu frames @ engine rate %d Hz", deckIndex,
            deck.totalFrames(), kSampleRate);
    return true;
}

void DjMixerCore::play(int deckIndex) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    Deck &deck = mDecks[deckIndex];
    const size_t total = deck.totalFrames();
    if (total > 1 && deck.seekTarget < 0.0) {
        const bool atEnd = static_cast<size_t>(deck.readPosition) + 1 >= total;
        if (deck.reverse) {
            if (atEnd) {
                deck.readPosition = static_cast<double>(total - 2);  // reverse FROM the end
            } else if (deck.readPosition < 1.0) {
                deck.reverse = false;  // at the very start: nowhere to reverse to
            }
        } else if (atEnd) {
            deck.readPosition = 0.0;  // play after the end restarts the track
        }
    }
    if (!deck.isPlaying && deck.appliedTransport <= 0.0f) {
        // Starting from silence: start at the deck's actual speed and
        // direction, with no leftover glide from before it stopped.
        deck.glide = Deck::Glide::None;
        deck.backspinDecelerating = false;
        deck.slew = kSlewNormal;
        deck.appliedRate = deck.signedTargetRate();
    }
    deck.isPlaying = true;
}

void DjMixerCore::pause(int deckIndex) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].isPlaying = false;
}

void DjMixerCore::seek(int deckIndex, double positionSeconds) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (!std::isfinite(positionSeconds)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    Deck &deck = mDecks[deckIndex];
    const size_t total = deck.totalFrames();
    if (total < 2) return;  // nothing loaded

    // Stop 2 frames short of the end: interpolation needs idx+1, and a
    // seek to the very end shouldn't instantly flag the track finished.
    const auto maxFrame = static_cast<double>(total - 2);
    const double target = std::clamp(positionSeconds * kSampleRate, 0.0, maxFrame);

    // Seeking out of the loop leaves it (like on a CDJ).
    if (deck.loopActive && (target < deck.loopStart || target >= deck.loopEnd)) {
        deck.loopActive = false;
    }

    if (!deck.isPlaying && deck.appliedTransport <= 0.0f) {
        // Already silent: jump right now.
        deck.readPosition = target;
        deck.seekTarget = -1.0;
    } else {
        // Audible: let render() fade out, jump, fade back in.
        deck.seekTarget = target;
    }
}

void DjMixerCore::setTrim(int deckIndex, float trim) {
    if (deckIndex < 0 || deckIndex >= kDeckCount || !std::isfinite(trim)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].trim = std::clamp(trim, 0.0f, 8.0f);
}

void DjMixerCore::setEffect(int deckIndex, int type, float param, float amount, bool enabled) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].effect.set(type, param, amount, enabled);
}

void DjMixerCore::setGain(int deckIndex, float gain) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].channelGain = std::clamp(gain, 0.0f, 1.0f);
}

void DjMixerCore::setRate(int deckIndex, float rate) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (!std::isfinite(rate)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].targetRate = std::clamp(rate, kMinRate, kMaxRate);
}

void DjMixerCore::computeCrossfaderGains(float position, int curve,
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

void DjMixerCore::setCrossfader(float position, int curve) {
    float gainA = 1.0f;
    float gainB = 1.0f;
    computeCrossfaderGains(position, curve, gainA, gainB);

    // One lock for both decks - render() sees either the old mix or the
    // new mix, never a half-applied one.
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[0].crossfaderGain = gainA;
    mDecks[1].crossfaderGain = gainB;
}

void DjMixerCore::setReverse(int deckIndex, bool reversed) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    Deck &deck = mDecks[deckIndex];
    const bool changes = deck.reverse != reversed || deck.glide != Deck::Glide::None;
    // The user's intent wins over a running brake / backspin.
    deck.glide = Deck::Glide::None;
    deck.backspinDecelerating = false;
    deck.reverse = reversed;
    if (!deck.isPlaying) {
        // A paused deck adopts the new direction at once: when it plays it
        // must already be going that way, not glide in from the old one
        // (at the start or end of a track it would run out of road first).
        deck.appliedRate = deck.signedTargetRate();
        deck.slew = kSlewNormal;
    } else if (changes) {
        // A playing deck glides through zero, like a record changing direction.
        deck.slew = kSlewReverse;
    }
}

void DjMixerCore::brake(int deckIndex, float seconds) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (!std::isfinite(seconds)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    Deck &deck = mDecks[deckIndex];
    if (!deck.isPlaying || deck.buffer.empty()) return;
    if (deck.glide == Deck::Glide::Brake) return;  // already braking

    const float duration = std::clamp(seconds, kMinGlideSeconds, kMaxGlideSeconds);
    deck.glide = Deck::Glide::Brake;
    deck.backspinDecelerating = false;
    // Linear slowdown from the current speed to a stop in [duration].
    deck.glideSlew = std::max(std::fabs(deck.appliedRate), 0.25f) / duration;
}

void DjMixerCore::backspin(int deckIndex, float seconds) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (!std::isfinite(seconds)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    Deck &deck = mDecks[deckIndex];
    if (!deck.isPlaying || deck.buffer.empty()) return;

    const float duration = std::clamp(seconds, kMinGlideSeconds, kMaxGlideSeconds);
    deck.glide = Deck::Glide::Backspin;
    deck.backspinDecelerating = false;
    deck.glideSlew = kBackspinPeakRate / duration;
}

void DjMixerCore::prepareSfxPads() {
    {
        std::lock_guard<std::mutex> lock(mMutex);
        if (mPadsReady) return;
    }
    // Synthesize OUTSIDE the lock: it is the slow part.
    std::array<std::vector<float>, kSfxPadCount> pads;
    for (int p = 0; p < kSfxPadCount; ++p) pads[p] = sfx::synthesizePad(p, kSampleRate);

    std::lock_guard<std::mutex> lock(mMutex);
    if (mPadsReady) return;  // another thread finished first
    mPads = std::move(pads);
    mPadsReady = true;
}

void DjMixerCore::triggerSfxPad(int padIndex) {
    if (padIndex < 0 || padIndex >= kSfxPadCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    if (!mPadsReady) return;

    // Retrigger: the old sound fades out while the new one starts.
    for (auto &voice : mVoices) {
        if (voice.pad == padIndex && !voice.fading) {
            voice.fading = true;
            voice.fadeLeft = kSfxFadeFrames;
        }
    }
    for (auto &voice : mVoices) {
        if (voice.pad < 0) {
            voice = SfxVoice{padIndex, 0, false, 0};
            return;
        }
    }
    // Every voice is busy: drop this trigger rather than cut something off.
}

void DjMixerCore::stopSfx() {
    std::lock_guard<std::mutex> lock(mMutex);
    for (auto &voice : mVoices) {
        if (voice.pad >= 0 && !voice.fading) {
            voice.fading = true;
            voice.fadeLeft = kSfxFadeFrames;
        }
    }
}

void DjMixerCore::setSfxGain(float gain) {
    if (!std::isfinite(gain)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mSfxGain = std::clamp(gain, 0.0f, 1.0f);
}

void DjMixerCore::setEqGain(int deckIndex, int band, float gainDb) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (band < 0 || band >= kEqBandCount) return;
    if (!std::isfinite(gainDb)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].fx.eqGainDb[band] = std::clamp(gainDb, kEqMinDb, kEqMaxDb);
}

void DjMixerCore::setEqKill(int deckIndex, int band, bool kill) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (band < 0 || band >= kEqBandCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].fx.eqKill[band] = kill;
}

void DjMixerCore::setFilter(int deckIndex, float value) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (!std::isfinite(value)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].fx.filterTarget = std::clamp(value, -1.0f, 1.0f);
}

void DjMixerCore::setLoop(int deckIndex, double startSeconds, double lengthSeconds) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    if (!std::isfinite(startSeconds) || !std::isfinite(lengthSeconds)) return;
    std::lock_guard<std::mutex> lock(mMutex);
    Deck &deck = mDecks[deckIndex];
    const size_t total = deck.totalFrames();
    if (total < 2) return;  // nothing loaded

    // Stop 2 frames short of the end (interpolation needs frame idx+1).
    const auto lastFrame = static_cast<double>(total - 2);
    const double start = std::clamp(startSeconds * kSampleRate, 0.0, lastFrame);
    const double end = std::min(start + lengthSeconds * kSampleRate, lastFrame);
    if (end - start < static_cast<double>(kMinLoopFrames)) return;

    deck.loopStart = start;
    deck.loopEnd = end;
    deck.loopActive = true;
}

void DjMixerCore::clearLoop(int deckIndex) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    mDecks[deckIndex].loopActive = false;
}

void DjMixerCore::getLevels(double *out) {
    std::lock_guard<std::mutex> lock(mMutex);
    // Below -80 dB nothing is visible: report exact zero, so an idle mixer
    // reads the same every time and the meter channel can stay quiet.
    auto visible = [](float level) { return level < 1e-4f ? 0.0 : static_cast<double>(level); };
    for (int d = 0; d < kDeckCount; ++d) {
        out[2 * d] = visible(mDeckLevel[d][0]);
        out[2 * d + 1] = visible(mDeckLevel[d][1]);
    }
    out[2 * kDeckCount] = visible(mMasterLevel[0]);
    out[2 * kDeckCount + 1] = visible(mMasterLevel[1]);
    out[2 * kDeckCount + 2] = mClipHold > 0.0f ? 1.0 : 0.0;
}

std::vector<float> DjMixerCore::getWaveform(int deckIndex) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return {};
    std::lock_guard<std::mutex> lock(mMutex);
    return mDecks[deckIndex].waveform;
}

void DjMixerCore::getDeckStates(double *out) {
    std::lock_guard<std::mutex> lock(mMutex);
    for (int d = 0; d < kDeckCount; ++d) {
        const Deck &deck = mDecks[d];
        // While a seek is pending, report where we are GOING, so a slider
        // the user just released doesn't jump back for a tick.
        const double frame =
                deck.seekTarget >= 0.0 ? deck.seekTarget : deck.readPosition;
        out[d * kStateValuesPerDeck + 0] = frame / kSampleRate;
        out[d * kStateValuesPerDeck + 1] =
                static_cast<double>(deck.totalFrames()) / kSampleRate;
        out[d * kStateValuesPerDeck + 2] = deck.isPlaying ? 1.0 : 0.0;
        out[d * kStateValuesPerDeck + 3] = deck.reverse ? 1.0 : 0.0;
        out[d * kStateValuesPerDeck + 4] = deck.loopActive ? 1.0 : 0.0;
    }
}

void DjMixerCore::getTrackAnalysis(int deckIndex, double *out) {
    for (int i = 0; i < kAnalysisValuesPerDeck; ++i) out[i] = 0.0;
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    const BpmResult &a = mDecks[deckIndex].analysis;
    out[0] = a.bpm;
    out[1] = a.confidence;
    out[2] = a.firstBeatSeconds;
}

void DjMixerCore::stopAll() {
    std::lock_guard<std::mutex> lock(mMutex);
    for (auto &voice : mVoices) voice = SfxVoice();
    for (auto &deckLevel : mDeckLevel) deckLevel[0] = deckLevel[1] = 0.0f;
    mMasterLevel[0] = mMasterLevel[1] = 0.0f;
    mClipHold = 0.0f;
    for (auto &deck : mDecks) {
        clearSong(deck);
        deck.effect.stop();
    }
}

void DjMixerCore::clearSong(Deck &deck) {
    deck.isPlaying = false;
    std::vector<float>().swap(deck.buffer);  // frees the memory (clear() would keep it)
    deck.readPosition = 0.0;
    deck.appliedTransport = 0.0f;
    deck.seekTarget = -1.0;
    deck.analysis = BpmResult();
    std::vector<float>().swap(deck.waveform);
    deck.loopActive = false;
    deck.fx.engaged = false;
    deck.fx.wet = 0.0f;
    deck.fx.filterWasOn = false;
    deck.reverse = false;
    deck.glide = Deck::Glide::None;
    deck.backspinDecelerating = false;
    deck.slew = kSlewNormal;
}

void DjMixerCore::unloadTrack(int deckIndex) {
    if (deckIndex < 0 || deckIndex >= kDeckCount) return;
    std::lock_guard<std::mutex> lock(mMutex);
    clearSong(mDecks[deckIndex]);
    mDeckLevel[deckIndex][0] = mDeckLevel[deckIndex][1] = 0.0f;
}

namespace {

float dbToLinear(float db) { return std::pow(10.0f, db / 20.0f); }

/// Sweep-filter cutoff for a knob value: negative = low-pass 20 kHz..80 Hz,
/// positive = high-pass 20 Hz..8 kHz (both exponential, so the sweep feels
/// even).
double sweepCutoffHz(float value) {
    const double a = std::fabs(static_cast<double>(value));
    return value < 0.0f ? 20000.0 * std::pow(80.0 / 20000.0, a)
                        : 20.0 * std::pow(8000.0 / 20.0, a);
}

}  // namespace

void DjMixerCore::applyDeckFx(Deck &deck, float *buf, int32_t numFrames, float blockSeconds) {
    using S = Deck::Fx;
    Deck::Fx &fx = deck.fx;

    float target[kEqBandCount];
    bool wanted = std::fabs(fx.filterTarget) >= kFilterDeadZone;
    for (int b = 0; b < kEqBandCount; ++b) {
        target[b] = fx.eqKill[b] ? 0.0f : dbToLinear(fx.eqGainDb[b]);
        if (target[b] != 1.0f) wanted = true;
    }

    if (!fx.engaged) {
        if (!wanted) return;  // untouched: the signal passes through bit-for-bit

        // First use: build the crossover network and fade it in.
        const BiquadCoeffs lp1 = designLowPass(kEqLowMidHz, kButterworthQ, kSampleRate);
        const BiquadCoeffs hp1 = designHighPass(kEqLowMidHz, kButterworthQ, kSampleRate);
        const BiquadCoeffs lp2 = designLowPass(kEqMidHighHz, kButterworthQ, kSampleRate);
        const BiquadCoeffs hp2 = designHighPass(kEqMidHighHz, kButterworthQ, kSampleRate);
        auto setPair = [&fx](S::Section first, S::Section second, const BiquadCoeffs &c) {
            fx.sections[first].setCoeffs(c);
            fx.sections[second].setCoeffs(c);
        };
        setPair(S::kLp1a, S::kLp1b, lp1);
        setPair(S::kHp1a, S::kHp1b, hp1);
        setPair(S::kLp2a, S::kLp2b, lp2);
        setPair(S::kHp2a, S::kHp2b, hp2);
        setPair(S::kLpCa, S::kLpCb, lp2);
        setPair(S::kHpCa, S::kHpCb, hp2);
        for (auto &section : fx.sections) section.reset();
        fx.sweep.reset();
        for (int b = 0; b < kEqBandCount; ++b) fx.appliedGain[b] = target[b];
        fx.filterWasOn = false;
        fx.wet = 0.0f;
        fx.engaged = true;
    }

    // Sweep filter: follow the knob with a short glide; on / off at the dead zone.
    const float filterStep = kFilterSlewPerSecond * blockSeconds;
    fx.filterApplied += std::clamp(fx.filterTarget - fx.filterApplied, -filterStep, filterStep);
    const bool filterOn = std::fabs(fx.filterApplied) >= kFilterDeadZone;
    if (filterOn) {
        const double cutoff = sweepCutoffHz(fx.filterApplied);
        fx.sweep.setCoeffs(fx.filterApplied < 0.0f
                                   ? designLowPass(cutoff, kFilterQ, kSampleRate)
                                   : designHighPass(cutoff, kFilterQ, kSampleRate));
        if (!fx.filterWasOn) {  // switched on mid-signal: start with no glitch
            fx.sweep.primeDc(0, buf[0]);
            fx.sweep.primeDc(1, buf[1]);
        }
    }
    fx.filterWasOn = filterOn;

    const auto blockFrames = static_cast<float>(numFrames);
    float gain[kEqBandCount];
    float gainStep[kEqBandCount];
    for (int b = 0; b < kEqBandCount; ++b) {
        gain[b] = fx.appliedGain[b];
        gainStep[b] = (target[b] - gain[b]) / blockFrames;
    }
    const float wetEnd = std::min(1.0f, fx.wet + blockSeconds / kFxEngageSeconds);
    const float wetStep = (wetEnd - fx.wet) / blockFrames;
    float wet = fx.wet;

    for (int32_t f = 0; f < numFrames; ++f) {
        for (int b = 0; b < kEqBandCount; ++b) gain[b] += gainStep[b];
        wet += wetStep;
        for (int ch = 0; ch < kChannelCount; ++ch) {
            float &sample = buf[f * kChannelCount + ch];
            const float x = sample;
            // Split at 250 Hz into low / upper, then the upper part at 2.5 kHz into mid / high.
            const float low = fx.sections[S::kLp1b].process(ch, fx.sections[S::kLp1a].process(ch, x));
            const float upper = fx.sections[S::kHp1b].process(ch, fx.sections[S::kHp1a].process(ch, x));
            const float mid = fx.sections[S::kLp2b].process(ch, fx.sections[S::kLp2a].process(ch, upper));
            const float high = fx.sections[S::kHp2b].process(ch, fx.sections[S::kHp2a].process(ch, upper));
            // The low band goes through the same 2.5 kHz split and is added back up,
            // which lines its phase up with the others: at unity the three bands add
            // up to a flat response.
            const float lowAligned = fx.sections[S::kLpCb].process(ch, fx.sections[S::kLpCa].process(ch, low)) +
                                     fx.sections[S::kHpCb].process(ch, fx.sections[S::kHpCa].process(ch, low));
            float y = gain[0] * lowAligned + gain[1] * mid + gain[2] * high;
            if (filterOn) y = fx.sweep.process(ch, y);
            sample = x + (y - x) * wet;
        }
    }
    for (int b = 0; b < kEqBandCount; ++b) fx.appliedGain[b] = target[b];
    fx.wet = wetEnd;
}

void DjMixerCore::render(float *out, int32_t numFrames) {
    // Work in chunks no larger than the scratch buffer (real audio callbacks
    // are far smaller, so this is normally a single pass).
    int32_t done = 0;
    while (done < numFrames) {
        const int32_t n = std::min(numFrames - done, kMaxRenderFrames);
        renderChunk(out + static_cast<size_t>(done) * kChannelCount, n);
        done += n;
    }
}

void DjMixerCore::renderChunk(float *out, int32_t numFrames) {
    if (numFrames <= 0) return;
    std::memset(out, 0, sizeof(float) * numFrames * kChannelCount);

    std::lock_guard<std::mutex> lock(mMutex);

    const auto blockFrames = static_cast<float>(numFrames);
    const float blockSeconds = blockFrames / static_cast<float>(kSampleRate);
    // How much a meter falls in one block (see kMeterReleaseSeconds).
    const float meterDecay = std::exp(-blockSeconds / kMeterReleaseSeconds);

    for (auto &deck : mDecks) {
        const auto deckIdx = static_cast<size_t>(&deck - mDecks.data());
        const float targetGain = deck.targetGain();
        const bool seekPending = deck.seekTarget >= 0.0;

        // Transport gain: 1 while playing, 0 while paused or while a seek
        // is waiting to land. Ramped across the block exactly like gain
        // and rate, so pause / resume / seek are never hard cuts.
        const float targetTransport =
                (deck.isPlaying && !seekPending) ? 1.0f : 0.0f;

        if (deck.appliedTransport <= 0.0f && targetTransport <= 0.0f) {
            // Fully silent: nothing to render. Keep tracking the targets
            // so resuming starts at the right level and speed, and land a
            // pending seek now - the safe moment, we are silent. A paused
            // deck also forgets a brake / backspin that was in progress.
            mDeckLevel[deckIdx][0] *= meterDecay;  // silent: the meter just falls
            mDeckLevel[deckIdx][1] *= meterDecay;
            if (deck.effect.active()) {
                // Nothing plays, but the effect may still be ringing (echoes,
                // reverb): pausing a deck must not cut them off.
                float *tail = mScratch.data();
                std::memset(tail, 0, sizeof(float) * numFrames * kChannelCount);
                deck.effect.process(tail, numFrames);
                float tailLeft = 0.0f;
                float tailRight = 0.0f;
                for (int32_t i = 0; i < numFrames; ++i) {
                    out[2 * i] += tail[2 * i];
                    out[2 * i + 1] += tail[2 * i + 1];
                    tailLeft = std::max(tailLeft, std::fabs(tail[2 * i]));
                    tailRight = std::max(tailRight, std::fabs(tail[2 * i + 1]));
                }
                mDeckLevel[deckIdx][0] = std::max(mDeckLevel[deckIdx][0], tailLeft);
                mDeckLevel[deckIdx][1] = std::max(mDeckLevel[deckIdx][1], tailRight);
            }
            deck.appliedGain = targetGain;
            deck.glide = Deck::Glide::None;
            deck.backspinDecelerating = false;
            deck.slew = kSlewNormal;
            deck.appliedRate = deck.signedTargetRate();
            if (seekPending) {
                deck.readPosition = deck.seekTarget;
                deck.seekTarget = -1.0;
            }
            continue;
        }

        const size_t total = deck.totalFrames();
        double pos = deck.readPosition;

        // Where is the speed heading this block, and how fast may it get
        // there? While the deck is fading out (pausing, or waiting for a
        // seek) the speed is frozen, so a fade never changes pitch.
        float desiredRate = deck.appliedRate;
        float slew = kSlewNormal;
        if (deck.isPlaying && !seekPending) {
            switch (deck.glide) {
                case Deck::Glide::Brake:
                    desiredRate = 0.0f;
                    slew = deck.glideSlew;
                    break;
                case Deck::Glide::Backspin:
                    if (deck.backspinDecelerating) {
                        desiredRate = 0.0f;
                        slew = deck.glideSlew;
                    } else {
                        desiredRate = -kBackspinPeakRate;
                        slew = kBackspinAttackSlew;
                    }
                    break;
                case Deck::Glide::None:
                default:
                    desiredRate = deck.signedTargetRate();
                    slew = deck.slew;
                    break;
            }
        }
        const float maxStep = slew * blockSeconds;
        const float blockEndRate =
                deck.appliedRate +
                std::clamp(desiredRate - deck.appliedRate, -maxStep, maxStep);

        // Per-block linear ramps for gain, rate and transport: each goes
        // from last block's value to this block's target, so slider
        // drags, speed changes, pause and seek are all continuous curves
        // instead of per-block steps (audible as zipper noise or clicks).
        const float gainStep = (targetGain - deck.appliedGain) / blockFrames;
        const float rateStep = (blockEndRate - deck.appliedRate) / blockFrames;
        const float transportStep =
                (targetTransport - deck.appliedTransport) / blockFrames;
        float gain = deck.appliedGain;
        float rate = deck.appliedRate;
        float transport = deck.appliedTransport;

        // Each deck is rendered into its own buffer first, so its EQ and
        // filter can be applied before it joins the mix.
        float *scratch = mScratch.data();
        std::memset(scratch, 0, sizeof(float) * numFrames * kChannelCount);

        // Loop: when playing past the loop end, wrap back to its start.
        // Near the end the output blends into the audio just BEFORE the loop
        // start (position minus the loop length), which is exactly what
        // plays next - so the value at the wrap is continuous.
        const bool loopOn = deck.loopActive;
        const double loopStart = deck.loopStart;
        const double loopEnd = deck.loopEnd;
        const double loopLength = loopEnd - loopStart;
        const double loopFade = std::min(static_cast<double>(kLoopCrossfadeFrames),
                                         std::min(loopLength * 0.5, loopStart));
        const double loopFadeStart = loopEnd - loopFade;
        constexpr float kHalfPi = 1.57079632679f;

        bool hitStart = false;
        for (int32_t f = 0; f < numFrames; ++f) {
            if (pos < 0.0) {  // reversed past the start of the track
                pos = 0.0;
                hitStart = true;
                break;
            }
            const auto idx = static_cast<size_t>(pos);
            // Interpolation needs frame idx+1; at or past the last frame
            // the track is over.
            if (idx + 1 >= total) {
                pos = static_cast<double>(total);
                break;
            }
            const auto frac = static_cast<float>(pos - static_cast<double>(idx));
            gain += gainStep;
            rate += rateStep;
            transport += transportStep;

            const size_t i0 = idx * kChannelCount;
            const size_t i1 = i0 + kChannelCount;
            const float left =
                    deck.buffer[i0] + (deck.buffer[i1] - deck.buffer[i0]) * frac;
            const float right =
                    deck.buffer[i0 + 1] + (deck.buffer[i1 + 1] - deck.buffer[i0 + 1]) * frac;
            float outLeft = left;
            float outRight = right;
            if (loopOn && loopFade > 0.0 && rate > 0.0f && pos >= loopFadeStart) {
                const double other = pos - loopLength;  // the audio just before the loop start
                if (other >= 0.0) {
                    const auto oIdx = static_cast<size_t>(other);
                    const auto oFrac = static_cast<float>(other - static_cast<double>(oIdx));
                    const size_t j0 = oIdx * kChannelCount;
                    const size_t j1 = j0 + kChannelCount;
                    const float oLeft = deck.buffer[j0] + (deck.buffer[j1] - deck.buffer[j0]) * oFrac;
                    const float oRight = deck.buffer[j0 + 1] + (deck.buffer[j1 + 1] - deck.buffer[j0 + 1]) * oFrac;
                    const auto t = static_cast<float>((pos - loopFadeStart) / loopFade);
                    const float gainOut = std::cos(t * kHalfPi);
                    const float gainIn = std::sin(t * kHalfPi);
                    outLeft = left * gainOut + oLeft * gainIn;
                    outRight = right * gainOut + oRight * gainIn;
                }
            }
            const float speedGain = std::min(1.0f, std::fabs(rate) * kSpeedGainSlope);
            const float level = gain * transport * speedGain;
            scratch[f * kChannelCount] += outLeft * level;
            scratch[f * kChannelCount + 1] += outRight * level;

            pos += rate;
            if (loopOn) {
                if (pos >= loopEnd) {
                    pos -= loopLength;
                } else if (pos < loopStart && rate < 0.0f) {
                    pos += loopLength;
                }
            }
        }
        if (pos < 0.0) {
            pos = 0.0;
            hitStart = true;
        }
        applyDeckFx(deck, scratch, numFrames, blockSeconds);
        deck.effect.process(scratch, numFrames);  // send effect: after volume, crossfader and EQ
        float peakLeft = 0.0f;
        float peakRight = 0.0f;
        for (int32_t i = 0; i < numFrames; ++i) {
            const float l = scratch[2 * i];
            const float r = scratch[2 * i + 1];
            out[2 * i] += l;
            out[2 * i + 1] += r;
            peakLeft = std::max(peakLeft, std::fabs(l));
            peakRight = std::max(peakRight, std::fabs(r));
        }
        mDeckLevel[deckIdx][0] = std::max(peakLeft, mDeckLevel[deckIdx][0] * meterDecay);
        mDeckLevel[deckIdx][1] = std::max(peakRight, mDeckLevel[deckIdx][1] * meterDecay);
        deck.appliedGain = targetGain;
        deck.appliedRate = blockEndRate;
        deck.appliedTransport = targetTransport;
        deck.readPosition = pos;

        if (hitStart) {
            // Reversed all the way to the start: stop there, silently
            // (no fade-out block that would replay the first milliseconds
            // forwards), and turn reverse off.
            deck.isPlaying = false;
            deck.reverse = false;
            deck.glide = Deck::Glide::None;
            deck.backspinDecelerating = false;
            deck.slew = kSlewNormal;
            deck.appliedRate = deck.targetRate;
            deck.appliedTransport = 0.0f;
            DJ_LOGI("Deck reached the start of the track while reversed");
            continue;
        }

        // Brake / backspin bookkeeping.
        if (deck.glide == Deck::Glide::Brake) {
            if (std::fabs(blockEndRate) < kGlideDoneRate) {
                // Stopped: pause here. The speed is left near zero - the
                // fade-out block that follows holds it there.
                deck.glide = Deck::Glide::None;
                deck.slew = kSlewNormal;
                deck.isPlaying = false;
            }
        } else if (deck.glide == Deck::Glide::Backspin) {
            if (!deck.backspinDecelerating) {
                if (blockEndRate <= -kBackspinPeakRate + 0.01f) {
                    deck.backspinDecelerating = true;
                }
            } else if (std::fabs(blockEndRate) < kGlideDoneRate) {
                // Wound down to a stop: spin back up to normal, forwards.
                deck.glide = Deck::Glide::None;
                deck.backspinDecelerating = false;
                deck.reverse = false;
                deck.slew = kSlewReverse;
            }
        } else if (deck.slew != kSlewNormal &&
                   std::fabs(blockEndRate - desiredRate) < 0.01f) {
            deck.slew = kSlewNormal;  // glide finished
        }

        if (seekPending) {
            // This block faded the deck to silence (its target transport
            // was 0): land the seek now. Next block fades back in.
            deck.readPosition = deck.seekTarget;
            deck.seekTarget = -1.0;
        } else if (static_cast<size_t>(pos) + 1 >= total) {
            deck.isPlaying = false;
            DJ_LOGI("Deck finished playback");
        }
    }

    // Sound-effect pads: mixed in AFTER the decks, so the crossfader and
    // the deck volumes never touch them.
    {
        const float sfxStep = (mSfxGain - mAppliedSfxGain) / blockFrames;
        for (auto &voice : mVoices) {
            if (voice.pad < 0) continue;
            const std::vector<float> &buf = mPads[static_cast<size_t>(voice.pad)];
            const size_t padFrames = buf.size() / kChannelCount;
            float gain = mAppliedSfxGain;
            for (int32_t f = 0; f < numFrames; ++f) {
                if (voice.position >= padFrames) {  // played to its end
                    voice = SfxVoice();
                    break;
                }
                float fade = 1.0f;
                if (voice.fading) {
                    if (voice.fadeLeft <= 0) {  // fade-out finished
                        voice = SfxVoice();
                        break;
                    }
                    fade = static_cast<float>(voice.fadeLeft) / static_cast<float>(kSfxFadeFrames);
                    --voice.fadeLeft;
                }
                gain += sfxStep;
                const size_t i0 = voice.position * kChannelCount;
                out[f * kChannelCount] += buf[i0] * gain * fade;
                out[f * kChannelCount + 1] += buf[i0 + 1] * gain * fade;
                ++voice.position;
            }
        }
        mAppliedSfxGain = mSfxGain;
    }

    // Master meter: measured BEFORE the safety clamp below, so a mix that
    // is too hot shows as above 1.0 instead of being hidden by the limiter.
    {
        float peakLeft = 0.0f;
        float peakRight = 0.0f;
        for (int32_t i = 0; i < numFrames; ++i) {
            peakLeft = std::max(peakLeft, std::fabs(out[2 * i]));
            peakRight = std::max(peakRight, std::fabs(out[2 * i + 1]));
        }
        mMasterLevel[0] = std::max(peakLeft, mMasterLevel[0] * meterDecay);
        mMasterLevel[1] = std::max(peakRight, mMasterLevel[1] * meterDecay);
        if (std::max(peakLeft, peakRight) > 1.0f) {
            mClipHold = kClipHoldSeconds;
        } else {
            mClipHold = std::max(0.0f, mClipHold - blockSeconds);
        }
    }

    // Safety clamp - prevents harsh digital clipping if both decks are
    // loud simultaneously.
    const int32_t totalSamples = numFrames * kChannelCount;
    for (int32_t i = 0; i < totalSamples; ++i) {
        out[i] = std::clamp(out[i], -1.0f, 1.0f);
    }
}
