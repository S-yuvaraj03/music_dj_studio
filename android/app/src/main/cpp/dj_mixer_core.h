#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <mutex>
#include <vector>

#include "bpm_detector.h"
#include "sfx_synth.h"

/// The platform-neutral heart of the DJ engine: two decks, resampling to
/// one engine rate, per-block gain / rate / transport ramps, crossfader,
/// click-free seek, and state reporting.
///
/// It knows nothing about Oboe, Android or iOS. A platform "shell" owns
/// the output stream and calls render() from its audio callback (see
/// DjAudioEngine for Android). Because render() is just a function, the
/// same core can also run OFFLINE - faster than real time - to bake a mix
/// to a file, and it can be unit-tested on any computer.
///
/// Threading: every public method takes the core's mutex, and render()
/// takes it once per audio block. The lock is only ever contended for the
/// few microseconds a control call needs, but it is still a lock on the
/// audio thread - a known tradeoff (a lock-free design would be the
/// professional upgrade), covered by a ThreadSanitizer stress test.
class DjMixerCore {
public:
    static constexpr int kDeckCount = 2;

    // Values per deck written by getDeckStates().
    static constexpr int kStateValuesPerDeck = 4;

    // Values per deck written by getTrackAnalysis().
    static constexpr int kAnalysisValuesPerDeck = 3;

    // Fixed engine format: every track is resampled to this at load time.
    static constexpr int32_t kSampleRate = 48000;
    static constexpr int32_t kChannelCount = 2;

    // Crossfader curve IDs - must match CrossfaderCurve.nativeId in Dart
    // (lib/features/dj_studio/domain/entities/crossfader_curve.dart).
    static constexpr int kCurveLinear = 0;
    static constexpr int kCurveEqualPower = 1;
    static constexpr int kCurveFullCenter = 2;

    // Safety net only - the UI offers a much narrower range. A rate of 0
    // or below would freeze or reverse the read head.
    static constexpr float kMinRate = 0.25f;
    static constexpr float kMaxRate = 4.0f;

    // --- speed gliding (reverse, brake, backspin) ---
    // How fast the deck's speed may change, in speed units per second. A
    // speed slider move is effectively instant; reversing glides through zero
    // like a record changing direction (+1 -> -1 takes 0.25 s).
    static constexpr float kSlewNormal = 10000.0f;
    static constexpr float kSlewReverse = 8.0f;
    // Backspin: wind backwards to this speed, then decelerate to a stop.
    static constexpr float kBackspinPeakRate = 3.0f;
    static constexpr float kBackspinAttackSlew = 40.0f;
    static constexpr float kMinGlideSeconds = 0.05f;
    static constexpr float kMaxGlideSeconds = 10.0f;
    // Below this speed a brake / backspin counts as stopped.
    static constexpr float kGlideDoneRate = 0.03f;
    // Output level falls off below speed 1/kSpeedGainSlope, like a record
    // slowing down (the cartridge's output follows the groove's speed), so
    // a brake fades out instead of ending on a held DC value.
    static constexpr float kSpeedGainSlope = 5.0f;

    // --- sound-effect pads ---
    static constexpr int kSfxPadCount = sfx::kPadCount;
    static constexpr int kMaxSfxVoices = 16;
    static constexpr float kDefaultSfxGain = 0.8f;
    // A pad that is retriggered or stopped fades out over this many frames
    // (5 ms) instead of cutting off - a hard cut is a click.
    static constexpr int kSfxFadeFrames = 240;

    /// Resamples [pcmData] (interleaved float at [sourceSampleRate] /
    /// [channelCount]) to the engine format and starts it playing on deck
    /// [deckIndex]. Returns false - changing nothing - for a bad deck
    /// index or input the resampler cannot make sense of.
    bool loadTrack(int deckIndex, const float *pcmData, size_t sampleCount,
                   int32_t sourceSampleRate, int32_t channelCount);

    void play(int deckIndex);
    void pause(int deckIndex);

    /// Jumps to [positionSeconds] (track time). If the deck is audible the
    /// jump is click-free: render() fades the deck out over one block,
    /// jumps while silent, then fades back in. Never changes play/pause.
    void seek(int deckIndex, double positionSeconds);

    /// Per-deck channel volume (0..1), multiplied with the crossfader
    /// gain. Changes are smoothed inside render().
    void setGain(int deckIndex, float gain);

    /// Playback rate: 1.0 = normal. Speed and pitch move together
    /// (turntable-style). Clamped to [kMinRate, kMaxRate], glided over one
    /// block so a slider drag has no pitch steps.
    void setRate(int deckIndex, float rate);

    /// [position]: 0.0 = all Deck A, 1.0 = all Deck B. Sets both decks'
    /// crossfader gains under ONE lock, so render() can never observe a
    /// half-updated mix.
    void setCrossfader(float position, int curve);

    /// Play backwards (true) or forwards (false). While playing, the speed
    /// glides through zero rather than flipping instantly (no click, and it
    /// sounds like a record changing direction). Reaching the start of the
    /// track stops the deck and turns reverse off. Cancels a running
    /// brake / backspin.
    void setReverse(int deckIndex, bool reversed);

    /// Turntable-style stop: speed (and pitch) ramps down to zero over
    /// [seconds], the sound fading as it slows, then the deck pauses. Does
    /// nothing on a deck that is not playing.
    void brake(int deckIndex, float seconds);

    /// Rewinds fast, decelerating to a stop over [seconds], then spins back
    /// up to normal speed and plays on forward. Does nothing on a deck that
    /// is not playing.
    void backspin(int deckIndex, float seconds);

    /// Synthesizes the pad sounds (once - later calls do nothing). Takes
    /// tens of milliseconds: call it from a background thread, before the
    /// first pad is triggered. Pads are silent until it has run.
    void prepareSfxPads();

    /// Plays pad [padIndex] on top of the decks. Pads are mixed in AFTER the
    /// decks, so the crossfader and the deck volumes never touch them.
    /// Triggering a pad that is already sounding fades the old one out while
    /// a fresh one starts. Ignored when all voices are busy.
    void triggerSfxPad(int padIndex);

    /// Fades out every pad that is sounding.
    void stopSfx();

    /// Pad volume 0..1, smoothed like the deck volumes.
    void setSfxGain(float gain);

    /// Per deck, writes kStateValuesPerDeck doubles into [out]:
    ///   [0] position in seconds, [1] duration in seconds,
    ///   [2] 1.0 if playing (the requested state), else 0.0,
    ///   [3] 1.0 if the deck is set to play in reverse, else 0.0.
    /// [out] must hold kDeckCount * kStateValuesPerDeck doubles.
    void getDeckStates(double *out);

    /// Tempo analysis of the track loaded on [deckIndex], computed once
    /// when it loaded. Writes kAnalysisValuesPerDeck doubles into [out]:
    ///   [0] BPM (0 = no reliable tempo), [1] confidence 0..1,
    ///   [2] first beat in seconds from the start of the track.
    /// All zeros for an empty deck or a bad index.
    void getTrackAnalysis(int deckIndex, double *out);

    /// Empties both decks (playback state only - volumes, speeds and the
    /// crossfader are kept).
    void stopAll();

    /// Mixes [numFrames] frames of interleaved stereo float into [out],
    /// overwriting it. Called from the audio callback.
    void render(float *out, int32_t numFrames);

private:
    struct Deck {
        std::vector<float> buffer;  // interleaved stereo at kSampleRate
        // Fractional read head (in frames) - needed once playback rate is
        // not exactly 1.0, since we land between two samples.
        double readPosition = 0.0;
        bool isPlaying = false;

        // Final volume = channelGain * crossfaderGain. appliedGain is what
        // render() actually used last block; it ramps toward the target
        // each block, so slider moves never "step".
        float channelGain = 1.0f;
        float crossfaderGain = 1.0f;
        float appliedGain = 1.0f;

        // Playback rate: 1.0 = normal. appliedRate ramps toward
        // targetRate once per block, like appliedGain does.
        float targetRate = 1.0f;
        float appliedRate = 1.0f;

        // Transport gain: 1.0 while playing, 0.0 while paused or while a
        // seek is waiting to land. appliedTransport ramps toward it once
        // per block, so pause / resume / seek are never hard cuts.
        float appliedTransport = 0.0f;

        // Pending seek target in frames, or < 0 for none (see seek()).
        double seekTarget = -1.0;

        // Tempo analysis of the loaded track (see bpm_detector.h).
        BpmResult analysis;

        // Reverse playback, and the brake / backspin speed effects.
        bool reverse = false;
        enum class Glide { None, Brake, Backspin };
        Glide glide = Glide::None;
        float slew = kSlewNormal;        // max speed change per second
        float glideSlew = 0.0f;          // slew used while braking / decelerating
        bool backspinDecelerating = false;

        size_t totalFrames() const { return buffer.size() / kChannelCount; }
        float targetGain() const { return channelGain * crossfaderGain; }
        float signedTargetRate() const { return reverse ? -targetRate : targetRate; }
    };

    std::mutex mMutex;
    std::array<Deck, kDeckCount> mDecks;

    // Sound-effect pads: synthesized buffers plus a pool of playing voices.
    struct SfxVoice {
        int pad = -1;  // -1 = free
        size_t position = 0;
        bool fading = false;
        int fadeLeft = 0;
    };
    std::array<std::vector<float>, kSfxPadCount> mPads;
    bool mPadsReady = false;
    std::array<SfxVoice, kMaxSfxVoices> mVoices;
    float mSfxGain = kDefaultSfxGain;
    float mAppliedSfxGain = kDefaultSfxGain;

    static std::vector<float> resampleToEngineRate(
            const float *src, size_t sampleCount, int32_t srcChannels,
            int32_t srcRate);
    static void computeCrossfaderGains(float position, int curve,
                                       float &gainA, float &gainB);
};
