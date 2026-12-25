#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <vector>

/// A deck's send effect: echo, reverb or flanger, one at a time.
///
/// It works on a deck's audio AFTER the deck's volume and the crossfader, like
/// the send effect of a DJ mixer: pull the crossfader away, or pause the deck,
/// and the echoes and the reverb tail keep ringing out. The effect adds its
/// wet sound to the dry sound; switched off it fades its input out and lets
/// the tail die away by itself. While idle (off, and the tail gone) it does
/// nothing at all, so it costs nothing and leaves the audio bit-exact.
///
/// Not thread-safe by itself: the mixing core calls it under its own lock.
class DeckEffect {
public:
    enum Type { kEcho = 0, kReverb = 1, kFlanger = 2, kTypeCount = 3 };

    static constexpr int kSampleRate = 48000;

    /// What [param] means depends on the type:
    ///   echo    - delay time in seconds (0.02 .. 2.0)
    ///   reverb  - room size (0 = small .. 1 = large)
    ///   flanger - seconds for one sweep (0.5 .. 20)
    /// [amount] 0..1 is the wet level (and, for the echo, how many repeats).
    static constexpr float kEchoMinSeconds = 0.02f;
    static constexpr float kEchoMaxSeconds = 2.0f;
    static constexpr float kFlangerMinSeconds = 0.5f;
    static constexpr float kFlangerMaxSeconds = 20.0f;

    DeckEffect() = default;

    /// Sets everything at once. A bad type, or a non-finite param / amount,
    /// is ignored; the others still apply. The memory the effect needs is
    /// allocated the first time it is switched on.
    void set(int type, float param, float amount, bool enabled);

    /// Adds the effect to [stereo] (interleaved) in place.
    void process(float *stereo, int32_t frames);

    /// False when process() would change nothing (off and no tail left).
    bool active() const;

    /// Silence at once: switched off and the tail cleared.
    void stop();

private:
    void allocate();
    void reset();                      // clears the sound, keeps the settings
    void switchTo(int type);
    void updateDerived();
    void tick(float inL, float inR, float &wetL, float &wetR);

    struct Comb {
        std::vector<float> buffer;
        size_t pos = 0;
        float store = 0.0f;
    };
    struct AllPass {
        std::vector<float> buffer;
        size_t pos = 0;
    };

    bool mAllocated = false;

    // Settings.
    int mType = kEcho;        // what is sounding
    int mTargetType = kEcho;  // what was asked for (a change fades through silence)
    float mParam = 0.5f;
    float mAmountTarget = 0.5f;
    bool mEnabled = false;

    // Smoothed values.
    float mSend = 0.0f;
    float mAmount = 0.0f;
    float mSwapGain = 1.0f;
    int64_t mIdleFrames = 1 << 30;  // frames the tail has been silent (big = idle)

    // Echo.
    std::vector<float> mEchoL, mEchoR;
    size_t mEchoPos = 0;
    float mEchoDelay = 0.0f;   // samples, glides to the target
    float mEchoTarget = 0.0f;
    float mDampL = 0.0f, mDampR = 0.0f;

    // Reverb.
    std::array<Comb, 8> mCombL, mCombR;
    std::array<AllPass, 4> mAllPassL, mAllPassR;

    // Flanger.
    std::vector<float> mFlangerL, mFlangerR;
    size_t mFlangerPos = 0;
    float mLfoPhase = 0.0f;
    float mLfoIncrement = 0.0f;
};
