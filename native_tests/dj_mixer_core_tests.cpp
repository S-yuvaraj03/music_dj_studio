// Unit tests for DjMixerCore - the platform-neutral mixing engine.
// No Android, no audio device: the tests call render() directly and
// inspect the samples. Build + run: see README.md in this folder.
#include "dj_mixer_core.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

static int g_failures = 0;
#define CHECK(cond, msg)                                       \
    do {                                                       \
        if (cond) { std::printf("ok:   %s\n", msg); }          \
        else { std::printf("FAIL: %s\n", msg); ++g_failures; } \
    } while (0)

namespace {
constexpr int kSr = 48000;
constexpr int kBlock = 256;

std::vector<float> makeSine(int frames) {
    std::vector<float> s(static_cast<size_t>(frames) * 2);
    for (int i = 0; i < frames; ++i) {
        const auto v = static_cast<float>(std::sin(2.0 * M_PI * 440.0 * i / kSr));
        s[2 * i] = v;
        s[2 * i + 1] = v * 0.5f;
    }
    return s;
}

std::vector<float> makeDc(int frames, float v) {
    return std::vector<float>(static_cast<size_t>(frames) * 2, v);
}

bool allZero(const std::vector<float> &v) {
    return std::all_of(v.begin(), v.end(), [](float x) { return x == 0.0f; });
}

std::vector<float> pull(DjMixerCore &e) {
    std::vector<float> out(kBlock * 2);
    e.render(out.data(), kBlock);
    return out;
}

int firstSilentBlock(DjMixerCore &e, int maxBlocks) {
    for (int b = 0; b < maxBlocks; ++b) {
        if (allZero(pull(e))) return b;
    }
    return -1;
}

double maxErrVsScaledSource(DjMixerCore &e, const std::vector<float> &src, double scale) {
    double maxErr = 0;
    for (int b = 0; b < 4; ++b) {
        const auto out = pull(e);
        for (int f = 0; f < kBlock; ++f) {
            maxErr = std::max(maxErr, std::fabs(out[2 * f] - scale * src[2 * (b * kBlock + f)]));
        }
    }
    return maxErr;
}

struct State { double pos, dur, playing; };
State stateOf(DjMixerCore &e, int deck) {
    double v[DjMixerCore::kDeckCount * DjMixerCore::kStateValuesPerDeck] = {};
    e.getDeckStates(v);
    const int b = deck * DjMixerCore::kStateValuesPerDeck;
    return {v[b], v[b + 1], v[b + 2]};
}

bool monotonic(const std::vector<float> &o, bool increasing) {
    for (int f = 1; f < kBlock; ++f) {
        const float prev = o[2 * (f - 1)], cur = o[2 * f];
        if (increasing ? (cur < prev - 1e-6f) : (cur > prev + 1e-6f)) return false;
    }
    return true;
}
}  // namespace

int main() {
    std::printf("=== playback, speed ===\n");

    {
        DjMixerCore e;
        auto src = makeSine(kSr);
        e.setRate(0, 1.0f);
        CHECK(e.loadTrack(0, src.data(), src.size(), kSr, 2), "deck 0 loads");
        double maxErr = 0;
        for (int b = 0; b < 20; ++b) {
            const auto out = pull(e);
            for (int f = 0; f < kBlock; ++f) {
                const int i = b * kBlock + f;
                maxErr = std::max(maxErr, (double)std::fabs(out[2 * f] - src[2 * i]));
                maxErr = std::max(maxErr, (double)std::fabs(out[2 * f + 1] - src[2 * i + 1]));
            }
        }
        CHECK(maxErr < 1e-5, "rate 1.0 reproduces the source exactly (both channels)");
    }

    for (float rate : {2.0f, 1.0f, 0.5f}) {
        DjMixerCore e;
        auto src = makeSine(kSr);
        e.setRate(0, rate);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        const int silentAt = firstSilentBlock(e, 1000);
        const double expected = (kSr / rate) / kBlock;
        char msg[120];
        std::snprintf(msg, sizeof msg, "rate %.2f ends after ~%.1f blocks (first silent block: %d)",
                      rate, expected, silentAt);
        CHECK(silentAt >= 0 && std::fabs(silentAt - expected) <= 1.5, msg);
    }

    {
        DjMixerCore e;
        auto src = makeSine(kSr);
        e.setRate(0, 0.5f);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        double maxErr = 0;
        for (int b = 0; b < 20; ++b) {
            const auto out = pull(e);
            for (int f = 0; f < kBlock; ++f) {
                const double t = (b * kBlock + f) * 0.5;
                maxErr = std::max(maxErr, std::fabs(out[2 * f] - std::sin(2.0 * M_PI * 440.0 * t / kSr)));
            }
        }
        CHECK(maxErr < 2e-3, "rate 0.5 matches the ideal half-speed sine");
    }

    {
        bool allFinished = true;
        for (float rate : {0.25f, 4.0f, 100.0f, -3.0f, 0.0f}) {
            for (int frames : {1, 2, 3, 100, 5000}) {
                DjMixerCore e;
                auto src = makeSine(frames);
                e.setRate(0, rate);
                e.loadTrack(0, src.data(), src.size(), kSr, 2);
                if (firstSilentBlock(e, 600) < 0) allFinished = false;
            }
        }
        CHECK(allFinished, "extreme rates and 1-5000 frame tracks finish cleanly (no OOB, no hang)");
        DjMixerCore e;
        e.setRate(0, std::nanf(""));
        e.setRate(0, INFINITY);
        e.setRate(7, 1.5f);
        CHECK(true, "NaN / inf / bad deck index are ignored without crashing");
    }

    std::printf("\n=== crossfader ===\n");
    {
        auto src = makeSine(kSr);
        {
            DjMixerCore e;
            e.setCrossfader(0.25f, DjMixerCore::kCurveLinear);
            e.loadTrack(0, src.data(), src.size(), kSr, 2);
            e.loadTrack(1, src.data(), src.size(), kSr, 2);
            CHECK(maxErrVsScaledSource(e, src, 1.0) < 1e-5, "linear crossfader: gains sum to 1");
        }
        {
            DjMixerCore e;
            e.setCrossfader(0.5f, DjMixerCore::kCurveEqualPower);
            e.loadTrack(0, src.data(), src.size(), kSr, 2);
            CHECK(maxErrVsScaledSource(e, src, std::cos(M_PI / 4)) < 1e-4, "equal-power at center = 0.707");
        }
        {
            DjMixerCore e;
            e.setCrossfader(0.25f, DjMixerCore::kCurveFullCenter);
            e.loadTrack(0, src.data(), src.size(), kSr, 2);
            CHECK(maxErrVsScaledSource(e, src, 1.0) < 1e-5, "full-center: deck A at full left of center");
        }
        {
            DjMixerCore e;
            auto dc = makeDc(kSr, 0.8f);
            e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
            auto out = pull(e);
            CHECK(std::fabs(out[0] - 0.8f) < 1e-5, "full gain before the crossfade starts");
            e.setCrossfader(1.0f, DjMixerCore::kCurveLinear);
            out = pull(e);
            CHECK(monotonic(out, false) && out[0] < 0.8f && out[0] > 0.7f, "gain glides down inside one block");
            CHECK(std::fabs(out[2 * (kBlock - 1)]) < 1e-5, "glide lands exactly on the target");
            CHECK(allZero(pull(e)), "block after the glide is silent");
        }
    }

    std::printf("\n=== state reporting ===\n");
    {
        DjMixerCore e;
        auto src = makeSine(kSr);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        State s = stateOf(e, 0);
        CHECK(std::fabs(s.dur - 1.0) < 1e-6 && s.playing == 1.0 && s.pos == 0.0,
              "state: 1.0 s track, playing, position 0");
        for (int i = 0; i < 10; ++i) pull(e);
        s = stateOf(e, 0);
        CHECK(std::fabs(s.pos - 10.0 * kBlock / kSr) < 1e-9, "state: position advanced by exactly 10 blocks");
        const State empty = stateOf(e, 1);
        CHECK(empty.dur == 0.0 && empty.playing == 0.0, "state: an unloaded deck reports 0 duration, not playing");
    }
    {
        DjMixerCore e;
        auto src = makeSine(kSr);
        e.setRate(0, 2.0f);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 10; ++i) pull(e);
        CHECK(std::fabs(stateOf(e, 0).pos - (10.0 * kBlock * 2.0) / kSr) < 1e-9,
              "state: position advances at 2x speed when rate is 2.0");
    }

    std::printf("\n=== click-free pause / resume ===\n");
    {
        DjMixerCore e;
        auto dc = makeDc(2 * kSr, 0.8f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        auto steady = pull(e);
        CHECK(std::fabs(steady[0] - 0.8f) < 1e-5 && std::fabs(steady[2 * (kBlock - 1)] - 0.8f) < 1e-5,
              "steady playback at full level");
        e.pause(0);
        auto fade = pull(e);
        CHECK(monotonic(fade, false) && fade[0] > 0.7f && fade[0] < 0.8f,
              "pause: output fades down inside one block (no hard cut)");
        CHECK(std::fabs(fade[2 * (kBlock - 1)]) < 1e-5, "pause: fade lands exactly on silence");
        CHECK(allZero(pull(e)), "paused deck is silent");
        const State frozen = stateOf(e, 0);
        for (int i = 0; i < 3; ++i) pull(e);
        CHECK(stateOf(e, 0).pos == frozen.pos && stateOf(e, 0).playing == 0.0,
              "paused deck's position stays frozen");
        e.play(0);
        auto rise = pull(e);
        CHECK(monotonic(rise, true) && rise[0] < 0.01f && std::fabs(rise[2 * (kBlock - 1)] - 0.8f) < 1e-5,
              "resume: output fades up inside one block");
        CHECK(std::fabs(pull(e)[0] - 0.8f) < 1e-5, "...and is back at full level afterwards");
    }

    std::printf("\n=== seek ===\n");
    {
        DjMixerCore e;
        auto src = makeSine(2 * kSr);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0);
        pull(e); pull(e);
        e.seek(0, 0.5);
        CHECK(stateOf(e, 0).pos == 0.5, "seek while paused: position is 0.5 s immediately");
        e.play(0);
        const auto rise = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f)
            err = std::max(err, std::fabs(rise[2 * f] - src[2 * (24000 + f)] * (f + 1) / 256.0));
        CHECK(err < 1e-5, "play after seek: audio starts at 0.5 s, fading in");
        const auto steady = pull(e);
        err = 0;
        for (int f = 0; f < kBlock; ++f)
            err = std::max(err, (double)std::fabs(steady[2 * f] - src[2 * (24000 + kBlock + f)]));
        CHECK(err < 1e-5, "...then plays the source exactly from there");
    }
    {
        DjMixerCore e;
        auto src = makeSine(2 * kSr);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        pull(e); pull(e);
        e.seek(0, 1.0);
        const auto n = pull(e);
        bool envelopeOk = true;
        for (int f = 0; f < kBlock; ++f) {
            const double bound = std::fabs(src[2 * (512 + f)]) * (256.0 - (f + 1)) / 256.0 + 1e-5;
            if (std::fabs(n[2 * f]) > bound) envelopeOk = false;
        }
        CHECK(envelopeOk && std::fabs(n[2 * (kBlock - 1)]) < 1e-5,
              "seek while playing: old audio fades out to exactly 0 first");
        CHECK(std::fabs(stateOf(e, 0).pos - 1.0) < 1e-9, "...then the seek lands at 1.0 s");
        const auto n1 = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f)
            err = std::max(err, std::fabs(n1[2 * f] - src[2 * (48000 + f)] * (f + 1) / 256.0));
        CHECK(err < 1e-5, "...and the new position fades in from silence");
        CHECK(std::fabs(n[2 * (kBlock - 1)] - n1[0]) < 0.02, "no jump across the seek (continuous: no click)");
        const auto n2 = pull(e);
        err = 0;
        for (int f = 0; f < kBlock; ++f)
            err = std::max(err, (double)std::fabs(n2[2 * f] - src[2 * (48000 + kBlock + f)]));
        CHECK(err < 1e-5, "...then plays the source exactly");
    }
    {
        DjMixerCore e;
        auto src = makeSine(kSr);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        e.seek(0, 9999.0);
        State s = stateOf(e, 0);
        CHECK(s.pos <= 1.0 && s.pos > 1.0 - 3.0 / kSr, "seek past the end clamps to just before the end");
        e.seek(0, -5.0);
        CHECK(stateOf(e, 0).pos == 0.0, "negative seek clamps to the start");
        e.seek(0, 0.25);
        const double before = stateOf(e, 0).pos;
        e.seek(0, std::nan(""));
        e.seek(5, 1.0);
        CHECK(stateOf(e, 0).pos == before, "NaN seek and bad deck index are ignored");
    }

    std::printf("\n=== end of track ===\n");
    {
        DjMixerCore e;
        auto src = makeSine(4800);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        CHECK(firstSilentBlock(e, 100) >= 0, "short track plays to its end");
        State s = stateOf(e, 0);
        CHECK(s.playing == 0.0 && std::fabs(s.pos - 0.1) < 1e-6,
              "end of track: state flips to not-playing at the end position");
        e.play(0);
        s = stateOf(e, 0);
        CHECK(s.playing == 1.0 && s.pos == 0.0, "play at the end restarts from the beginning");
        float peak = 0;
        for (float v : pull(e)) peak = std::max(peak, std::fabs(v));
        CHECK(peak > 0.05f, "...and audio comes out again");
    }
    {
        DjMixerCore e;
        e.play(1);
        CHECK(allZero(pull(e)) && stateOf(e, 1).playing == 0.0,
              "play on an unloaded deck is harmless (silence, no crash, doesn't stay 'playing')");
    }

    std::printf("\n=== new in 10h: input validation, resampler, stopAll ===\n");
    {
        DjMixerCore e;
        auto src = makeSine(100);
        CHECK(!e.loadTrack(0, nullptr, 10, kSr, 2), "null pcm rejected");
        CHECK(!e.loadTrack(0, src.data(), src.size(), 0, 2), "zero sample rate rejected");
        CHECK(!e.loadTrack(0, src.data(), src.size(), kSr, 0), "zero channel count rejected");
        CHECK(!e.loadTrack(0, src.data(), 1, kSr, 2), "less than one frame of samples rejected");
        CHECK(!e.loadTrack(7, src.data(), src.size(), kSr, 2), "bad deck index rejected");
        CHECK(stateOf(e, 0).dur == 0.0 && stateOf(e, 1).dur == 0.0, "...and none of those loaded anything");
    }
    {   // 24 kHz mono source -> 48 kHz stereo engine
        const int srcRate = 24000;
        std::vector<float> mono(srcRate);
        for (int i = 0; i < srcRate; ++i)
            mono[i] = static_cast<float>(std::sin(2.0 * M_PI * 440.0 * i / srcRate));
        DjMixerCore e;
        CHECK(e.loadTrack(0, mono.data(), mono.size(), srcRate, 1), "24 kHz mono track loads");
        CHECK(std::fabs(stateOf(e, 0).dur - 1.0) < 1e-3, "...duration is preserved after resampling to 48 kHz");
        double err = 0, chanDiff = 0;
        for (int b = 0; b < 4; ++b) {
            const auto out = pull(e);
            for (int f = 0; f < kBlock; ++f) {
                const double ideal = std::sin(2.0 * M_PI * 440.0 * (b * kBlock + f) / kSr);
                err = std::max(err, std::fabs(out[2 * f] - ideal));
                chanDiff = std::max(chanDiff, (double)std::fabs(out[2 * f] - out[2 * f + 1]));
            }
        }
        CHECK(err < 3e-3, "...pitch is preserved (still 440 Hz)");
        CHECK(chanDiff == 0.0, "...and mono is duplicated to both channels");
    }
    {   // 44.1 kHz stereo source -> 48 kHz
        const int srcRate = 44100;
        std::vector<float> st(static_cast<size_t>(srcRate) * 2);
        for (int i = 0; i < srcRate; ++i) {
            const auto v = static_cast<float>(std::sin(2.0 * M_PI * 440.0 * i / srcRate));
            st[2 * i] = v;
            st[2 * i + 1] = v;
        }
        DjMixerCore e;
        e.loadTrack(0, st.data(), st.size(), srcRate, 2);
        CHECK(std::fabs(stateOf(e, 0).dur - 1.0) < 1e-3, "44.1 kHz stereo track: duration preserved at 48 kHz");
        double err = 0;
        for (int b = 0; b < 4; ++b) {
            const auto out = pull(e);
            for (int f = 0; f < kBlock; ++f) {
                const double ideal = std::sin(2.0 * M_PI * 440.0 * (b * kBlock + f) / kSr);
                err = std::max(err, std::fabs(out[2 * f] - ideal));
            }
        }
        CHECK(err < 2e-3, "...and the pitch is preserved");
    }
    {
        DjMixerCore e;
        auto src = makeSine(kSr);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.loadTrack(1, src.data(), src.size(), kSr, 2);
        pull(e);
        e.stopAll();
        const State a = stateOf(e, 0), b = stateOf(e, 1);
        CHECK(a.dur == 0.0 && b.dur == 0.0 && a.playing == 0.0 && b.playing == 0.0, "stopAll empties both decks");
        CHECK(allZero(pull(e)), "...and renders silence");
        CHECK(e.loadTrack(0, src.data(), src.size(), kSr, 2) && stateOf(e, 0).playing == 1.0,
              "a deck can be loaded again after stopAll");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED",
                g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
