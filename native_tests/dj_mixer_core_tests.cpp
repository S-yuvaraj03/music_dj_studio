// Unit tests for DjMixerCore - the platform-neutral mixing engine.
// No Android, no audio device: the tests call render() directly and
// inspect the samples. Build + run: see README.md in this folder.
#include "dj_mixer_core.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <array>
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

struct State { double pos, dur, playing, rev, loop; };
State stateOf(DjMixerCore &e, int deck) {
    double v[DjMixerCore::kDeckCount * DjMixerCore::kStateValuesPerDeck] = {};
    e.getDeckStates(v);
    const int b = deck * DjMixerCore::kStateValuesPerDeck;
    return {v[b], v[b + 1], v[b + 2], v[b + 3], v[b + 4]};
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

    std::printf("\n=== new in 11a: tempo analysis on load ===\n");
    {
        // 30 s, 128 BPM drum-like track
        const double bpm = 128.0, seconds = 30.0, period = 60.0 / bpm;
        const size_t frames = static_cast<size_t>(seconds * kSr);
        std::vector<float> track(frames * 2, 0.0f);
        for (int k = 0; k * period < seconds; ++k) {
            const size_t i0 = static_cast<size_t>(k * period * kSr);
            double phase = 0.0;
            for (size_t i = 0; i < static_cast<size_t>(0.15 * kSr) && i0 + i < frames; ++i) {
                const double env = std::exp(-static_cast<double>(i) / (0.035 * kSr));
                phase += 2.0 * M_PI * (50.0 + 90.0 * std::exp(-static_cast<double>(i) / (0.012 * kSr))) / kSr;
                const auto v = static_cast<float>(0.9 * env * std::sin(phase));
                track[2 * (i0 + i)] += v;
                track[2 * (i0 + i) + 1] += v;
            }
        }
        DjMixerCore e;
        double a[DjMixerCore::kAnalysisValuesPerDeck];
        CHECK(e.loadTrack(0, track.data(), track.size(), kSr, 2), "128 BPM track loads");
        e.getTrackAnalysis(0, a);
        CHECK(std::fabs(a[0] - 128.0) < 0.2 && a[1] >= 0.8, "...and its tempo was analyzed on load (128 BPM)");
        e.getTrackAnalysis(1, a);
        CHECK(a[0] == 0.0 && a[1] == 0.0 && a[2] == 0.0, "an empty deck reports no analysis");
        e.getTrackAnalysis(9, a);
        CHECK(a[0] == 0.0, "a bad deck index reports no analysis (and does not crash)");
        e.stopAll();
        e.getTrackAnalysis(0, a);
        CHECK(a[0] == 0.0, "stopAll clears the analysis");
    }
    {
        // 44.1 kHz mono source: analysis must run on the RESAMPLED audio
        const int srcRate = 44100;
        const double bpm = 100.0, period = 60.0 / bpm;
        std::vector<float> mono(static_cast<size_t>(srcRate) * 30, 0.0f);
        for (int k = 0; k * period < 30; ++k) {
            const size_t i0 = static_cast<size_t>(k * period * srcRate);
            for (size_t i = 0; i < static_cast<size_t>(0.15 * srcRate) && i0 + i < mono.size(); ++i)
                mono[i0 + i] += static_cast<float>(0.9 * std::exp(-static_cast<double>(i) / (0.035 * srcRate)) * std::sin(2.0 * M_PI * 70.0 * i / srcRate));
        }
        DjMixerCore e;
        e.loadTrack(0, mono.data(), mono.size(), srcRate, 1);
        double a[DjMixerCore::kAnalysisValuesPerDeck];
        e.getTrackAnalysis(0, a);
        CHECK(std::fabs(a[0] - 100.0) < 0.5, "44.1 kHz mono track: tempo found at the engine rate (100 BPM)");
    }
    {
        DjMixerCore e;
        std::vector<float> silence(static_cast<size_t>(kSr) * 2 * 12, 0.0f);
        e.loadTrack(1, silence.data(), silence.size(), kSr, 2);
        double a[DjMixerCore::kAnalysisValuesPerDeck];
        e.getTrackAnalysis(1, a);
        CHECK(a[0] == 0.0 && stateOf(e, 1).dur > 11.9, "a silent track loads fine and simply has no tempo");
    }

    std::printf("\n=== new in PP1a: reverse, brake, backspin ===\n");
    auto sineHz = [](int frames, double hz, double amp) {
        std::vector<float> s(static_cast<size_t>(frames) * 2);
        for (int i = 0; i < frames; ++i) {
            const auto v = static_cast<float>(amp * std::sin(2.0 * M_PI * hz * i / kSr));
            s[2 * i] = v;
            s[2 * i + 1] = v;
        }
        return s;
    };
    auto lerpAt = [](const std::vector<float> &src, double pos) {
        const auto i = static_cast<size_t>(pos);
        const double fr = pos - static_cast<double>(i);
        return static_cast<double>(src[2 * i]) +
               (static_cast<double>(src[2 * (i + 1)]) - static_cast<double>(src[2 * i])) * fr;
    };

    {   // reverse while playing: glides through zero, then the source backwards
        DjMixerCore e;
        auto src = sineHz(6 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        e.seek(0, 3.0);
        e.play(0);
        for (int i = 0; i < 10; ++i) pull(e);
        e.setReverse(0, true);
        std::vector<double> deltas;
        std::vector<float> left;
        double prev = stateOf(e, 0).pos;
        for (int b = 0; b < 90; ++b) {
            const auto o = pull(e);
            for (int f = 0; f < kBlock; ++f) left.push_back(o[2 * f]);
            const double p = stateOf(e, 0).pos;
            deltas.push_back(p - prev);
            prev = p;
        }
        bool slowsDownSmoothly = true;
        for (size_t i = 1; i < deltas.size(); ++i)
            if (deltas[i] > deltas[i - 1] + 1e-9) slowsDownSmoothly = false;
        CHECK(deltas.front() > 0 && deltas.back() < 0 && slowsDownSmoothly,
              "reverse: speed glides down through zero and out the other side, like a record changing direction");
        double maxStep = 0;
        for (size_t i = 1; i < left.size(); ++i)
            maxStep = std::max(maxStep, static_cast<double>(std::fabs(left[i] - left[i - 1])));
        CHECK(maxStep < 0.02, "reverse: no click anywhere in the flip (largest sample-to-sample step stays small)");
        CHECK(stateOf(e, 0).rev == 1.0, "reverse: the deck reports reversed");
        const double p0 = stateOf(e, 0).pos * kSr;
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f) err = std::max(err, std::fabs(o[2 * f] - lerpAt(src, p0 - f)));
        CHECK(err < 1e-4, "reverse: the audio is the source read BACKWARDS, sample for sample");
    }
    {   // reverse + pause + play keeps going backwards
        DjMixerCore e;
        auto src = sineHz(6 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        e.seek(0, 3.0);
        e.setReverse(0, true);
        e.play(0);
        for (int i = 0; i < 20; ++i) pull(e);
        e.pause(0);
        for (int i = 0; i < 3; ++i) pull(e);
        const double frozen = stateOf(e, 0).pos;
        for (int i = 0; i < 3; ++i) pull(e);
        CHECK(stateOf(e, 0).pos == frozen && stateOf(e, 0).rev == 1.0, "reverse: pausing freezes the position and keeps the reverse setting");
        e.play(0);
        for (int i = 0; i < 10; ++i) pull(e);
        CHECK(stateOf(e, 0).pos < frozen && stateOf(e, 0).playing == 1.0, "reverse: resuming carries on backwards");
    }
    {   // reversing into the start of the track
        DjMixerCore e;
        auto src = sineHz(4 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        e.seek(0, 0.02);
        e.setReverse(0, true);
        e.play(0);
        for (int i = 0; i < 40; ++i) pull(e);
        const State s = stateOf(e, 0);
        CHECK(s.playing == 0.0 && s.pos == 0.0 && s.rev == 0.0, "reverse: reaching the start stops the deck there and turns reverse off");
        CHECK(allZero(pull(e)), "...and it stays silent (no replay of the first milliseconds)");
    }
    {   // play at the very start with reverse armed
        DjMixerCore e;
        auto src = sineHz(4 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        e.seek(0, 0.0);
        e.setReverse(0, true);
        CHECK(stateOf(e, 0).rev == 1.0, "reverse can be armed on a paused deck");
        e.play(0);
        CHECK(stateOf(e, 0).rev == 0.0 && stateOf(e, 0).playing == 1.0, "play at the very start cancels reverse (nowhere to go) and plays forwards");
    }
    {   // play at the END of a reversed deck runs backwards from the end
        DjMixerCore e;
        auto src = sineHz(kSr, 220.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        CHECK(firstSilentBlock(e, 400) >= 0, "(track played to its end)");
        e.setReverse(0, true);
        e.play(0);
        for (int i = 0; i < 6; ++i) pull(e);
        const double p1 = stateOf(e, 0).pos;
        for (int i = 0; i < 6; ++i) pull(e);
        const double p2 = stateOf(e, 0).pos;
        CHECK(p2 < p1 && p1 < 1.0 && stateOf(e, 0).playing == 1.0, "reverse: play at the end of the track runs backwards from the end");
    }
    {   // brake
        DjMixerCore e;
        auto src = makeSine(10 * kSr);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 10; ++i) pull(e);
        const double p0 = stateOf(e, 0).pos;
        e.brake(0, 1.0f);
        std::vector<float> left;
        std::vector<float> peaks;
        for (int b = 0; b < 230; ++b) {
            const auto o = pull(e);
            float peak = 0;
            for (int f = 0; f < kBlock; ++f) {
                left.push_back(o[2 * f]);
                peak = std::max(peak, std::fabs(o[2 * f]));
            }
            peaks.push_back(peak);
        }
        const State s = stateOf(e, 0);
        const double advance = s.pos - p0;
        CHECK(s.playing == 0.0, "brake: the deck has stopped by itself");
        CHECK(advance > 0.46 && advance < 0.53, "brake: coasted about half a second of track (a linear 1-second slowdown)");
        double maxStep = 0;
        for (size_t i = 1; i < left.size(); ++i)
            maxStep = std::max(maxStep, static_cast<double>(std::fabs(left[i] - left[i - 1])));
        CHECK(maxStep < 0.07, "brake: smooth all the way down - no click while slowing or stopping");
        CHECK(peaks[5] > 0.8f && peaks[180] < 0.35f && peaks[225] == 0.0f, "brake: full level at first, fading as it slows, silent once stopped");
        e.play(0);
        pull(e); pull(e);
        const double a = stateOf(e, 0).pos;
        pull(e);
        const double b2 = stateOf(e, 0).pos;
        CHECK(std::fabs((b2 - a) - 256.0 / kSr) < 1e-6, "brake: play afterwards is back at normal speed");
    }
    {   // backspin
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 220.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        e.seek(0, 3.0);
        e.play(0);
        for (int i = 0; i < 10; ++i) pull(e);
        const double p0 = stateOf(e, 0).pos;
        e.backspin(0, 1.0f);
        double minPos = p0, prev = p0, lastDelta = 0;
        std::vector<float> left;
        for (int b = 0; b < 320; ++b) {
            const auto o = pull(e);
            for (int f = 0; f < kBlock; ++f) left.push_back(o[2 * f]);
            const double p = stateOf(e, 0).pos;
            minPos = std::min(minPos, p);
            lastDelta = p - prev;
            prev = p;
        }
        const State s = stateOf(e, 0);
        CHECK(minPos < p0 - 1.0 && minPos > p0 - 2.2, "backspin: rewound about 1.5 s of the track");
        CHECK(s.playing == 1.0 && s.rev == 0.0, "backspin: then plays on, forwards");
        CHECK(std::fabs(lastDelta - 256.0 / kSr) < 1e-6, "backspin: back at normal speed afterwards");
        double maxStep = 0;
        for (size_t i = 1; i < left.size(); ++i)
            maxStep = std::max(maxStep, static_cast<double>(std::fabs(left[i] - left[i - 1])));
        CHECK(maxStep < 0.06, "backspin: smooth throughout - no clicks, even at the fastest rewind");
    }
    {   // brake / backspin do nothing on a paused deck
        DjMixerCore e;
        auto src = sineHz(4 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        const State a = stateOf(e, 0);
        e.brake(0, 1.0f);
        e.backspin(0, 1.0f);
        for (int i = 0; i < 5; ++i) pull(e);
        const State b = stateOf(e, 0);
        CHECK(a.pos == b.pos && b.playing == 0.0, "brake and backspin ignore a paused deck");
    }
    {   // resets and bad input
        DjMixerCore e;
        auto src = sineHz(4 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 5; ++i) pull(e);
        e.setReverse(0, true);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        CHECK(stateOf(e, 0).rev == 0.0, "loading a new track clears reverse");
        e.setReverse(0, true);
        e.stopAll();
        CHECK(stateOf(e, 0).rev == 0.0, "stopAll clears reverse");
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.setReverse(9, true);
        e.brake(7, 1.0f);
        e.backspin(-1, 1.0f);
        e.brake(0, std::nanf(""));
        e.backspin(0, INFINITY);
        CHECK(stateOf(e, 0).playing == 1.0, "bad deck index / NaN / infinite durations are ignored");
        e.brake(0, 0.0f);
        for (int i = 0; i < 40; ++i) pull(e);
        CHECK(stateOf(e, 0).playing == 0.0, "a zero-length brake is clamped to a short one (still stops cleanly)");
    }

    std::printf("\n=== new in PP1b: sound-effect pads in the mixer ===\n");
    auto maxStepOf = [](const std::vector<float> &v) {
        double m = 0;
        for (size_t i = 1; i < v.size(); ++i) m = std::max(m, static_cast<double>(std::fabs(v[i] - v[i - 1])));
        return m;
    };
    {
        DjMixerCore e;
        e.triggerSfxPad(sfx::kLaser);
        CHECK(allZero(pull(e)), "pads are silent until they are prepared");
        e.prepareSfxPads();
        e.prepareSfxPads();  // second call is a harmless no-op
        e.triggerSfxPad(sfx::kLaser);
        const auto expected = sfx::synthesizePad(sfx::kLaser, kSr);
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f)
            err = std::max(err, static_cast<double>(std::fabs(o[2 * f] - DjMixerCore::kDefaultSfxGain * expected[2 * f])));
        CHECK(err < 1e-5, "a triggered pad plays the synthesized sound at the default pad level");
        CHECK(std::fabs(o[2 * 100 + 1] - o[2 * 100]) < 1e-9, "...in both channels");
    }
    {
        DjMixerCore e;
        e.prepareSfxPads();
        e.setSfxGain(0.4f);
        pull(e);  // the level change ramps over this block
        e.triggerSfxPad(sfx::kLaser);
        const auto expected = sfx::synthesizePad(sfx::kLaser, kSr);
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f) err = std::max(err, static_cast<double>(std::fabs(o[2 * f] - 0.4 * expected[2 * f])));
        CHECK(err < 1e-5, "the pad volume control scales the pads");
        e.setSfxGain(std::nanf(""));
        e.triggerSfxPad(sfx::kLaser);
        CHECK(!allZero(pull(e)), "a NaN pad volume is ignored");
    }
    {   // independent of the crossfader and the deck volume
        DjMixerCore e;
        e.prepareSfxPads();
        auto dc = makeDc(2 * kSr, 0.5f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        e.setCrossfader(1.0f, DjMixerCore::kCurveLinear);  // deck A fully faded out
        pull(e); pull(e);
        e.triggerSfxPad(sfx::kClap);
        const auto expected = sfx::synthesizePad(sfx::kClap, kSr);
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f) err = std::max(err, static_cast<double>(std::fabs(o[2 * f] - 0.8 * expected[2 * f])));
        CHECK(err < 1e-5, "pads ignore the crossfader (deck A is faded out; the pad is still at full level)");
    }
    {   // sits on top of a playing deck
        DjMixerCore e;
        e.prepareSfxPads();
        auto dc = makeDc(2 * kSr, 0.3f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        pull(e);
        e.triggerSfxPad(sfx::kLaser);
        const auto expected = sfx::synthesizePad(sfx::kLaser, kSr);
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f) err = std::max(err, static_cast<double>(std::fabs(o[2 * f] - (0.3 + 0.8 * expected[2 * f]))));
        CHECK(err < 1e-5, "a pad is mixed on top of the music (deck 0.3 + pad)");
    }
    {   // several pads at once
        DjMixerCore e;
        e.prepareSfxPads();
        e.setSfxGain(0.3f);
        pull(e);
        e.triggerSfxPad(sfx::kClap);
        e.triggerSfxPad(sfx::kBoom);
        e.triggerSfxPad(sfx::kLaser);
        const auto a = sfx::synthesizePad(sfx::kClap, kSr), b = sfx::synthesizePad(sfx::kBoom, kSr), c = sfx::synthesizePad(sfx::kLaser, kSr);
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f) err = std::max(err, static_cast<double>(std::fabs(o[2 * f] - 0.3 * (a[2 * f] + b[2 * f] + c[2 * f]))));
        CHECK(err < 1e-5, "three pads at once add up (they do not steal each other)");
    }
    {   // retrigger of a sustained pad: no click
        DjMixerCore e;
        e.prepareSfxPads();
        e.triggerSfxPad(sfx::kAirhorn);
        std::vector<float> before;
        for (int i = 0; i < 30; ++i) { const auto o = pull(e); for (int f = 0; f < kBlock; ++f) before.push_back(o[2 * f]); }
        const double normalStep = maxStepOf(before);
        e.triggerSfxPad(sfx::kAirhorn);
        std::vector<float> all = before;
        for (int i = 0; i < 10; ++i) { const auto o = pull(e); for (int f = 0; f < kBlock; ++f) all.push_back(o[2 * f]); }
        CHECK(maxStepOf(all) < 2.5 * normalStep, "retriggering a sounding pad does not click (old one fades out as the new one starts)");
    }
    {   // a short pad ends by itself and can be fired again
        DjMixerCore e;
        e.prepareSfxPads();
        e.triggerSfxPad(sfx::kClap);
        for (int i = 0; i < 80; ++i) pull(e);
        CHECK(allZero(pull(e)), "a pad that has played to its end goes silent");
        e.triggerSfxPad(sfx::kClap);
        CHECK(!allZero(pull(e)), "...and can be fired again");
    }
    {   // stop
        DjMixerCore e;
        e.prepareSfxPads();
        e.triggerSfxPad(sfx::kAirhorn);
        for (int i = 0; i < 10; ++i) pull(e);
        e.stopSfx();
        const auto o = pull(e);
        float early = 0, late = 0;
        for (int f = 0; f < 24; ++f) early = std::max(early, std::fabs(o[2 * f]));
        for (int f = 216; f < 240; ++f) late = std::max(late, std::fabs(o[2 * f]));
        CHECK(early > 0.2f && late < 0.12f && o[2 * 250] == 0.0f && o[2 * 255] == 0.0f, "stop fades the pads out over 5 ms - no hard cut");
        CHECK(allZero(pull(e)), "...and then they are silent");
    }
    {   // abuse
        DjMixerCore e;
        e.prepareSfxPads();
        for (int i = 0; i < 40; ++i) e.triggerSfxPad(i % DjMixerCore::kSfxPadCount);
        e.triggerSfxPad(-1);
        e.triggerSfxPad(DjMixerCore::kSfxPadCount);
        e.triggerSfxPad(9999);
        float peak = 0;
        for (int i = 0; i < 20; ++i) for (float v : pull(e)) peak = std::max(peak, std::fabs(v));
        CHECK(peak > 0.05f && peak <= 1.0f, "40 rapid triggers and bad pad indices: no crash, still sounds, never beyond full scale");
        e.stopAll();
        CHECK(allZero(pull(e)), "stopAll silences the pads too");
    }

    std::printf("\n=== new in PP2a: per-deck EQ and filter sweep ===\n");
    // Pure test tones, so each one's level can be read back from the output.
    auto toneAmp = [](const std::vector<float> &m, double hz) {  // m: 4800 samples = integer cycles for multiples of 10 Hz
        const double w = 2.0 * M_PI * hz / kSr, c = 2.0 * std::cos(w);
        double s1 = 0, s2 = 0;
        for (float v : m) { const double s = v + c * s1 - s2; s2 = s1; s1 = s; }
        return 2.0 * std::sqrt(std::max(0.0, s1 * s1 + s2 * s2 - c * s1 * s2)) / static_cast<double>(m.size());
    };
    auto dbRatio = [](double a, double b) { return 20.0 * std::log10(std::max(a, 1e-12) / std::max(b, 1e-12)); };
    auto tonesTrack = [](std::initializer_list<double> freqs, double amp) {
        std::vector<float> s(static_cast<size_t>(10) * kSr * 2);
        for (size_t i = 0; i < s.size() / 2; ++i) {
            double v = 0;
            for (double f : freqs) v += amp * std::sin(2.0 * M_PI * f * static_cast<double>(i) / kSr);
            s[2 * i] = s[2 * i + 1] = static_cast<float>(v);
        }
        return s;
    };
    // settle, then read the level of 60 Hz / 1 kHz / 10 kHz in 0.1 s of output
    auto measure = [&](DjMixerCore &e) {
        for (int i = 0; i < 80; ++i) pull(e);
        std::vector<float> m;
        while (m.size() < 4800) {
            const auto o = pull(e);
            for (int f = 0; f < kBlock && m.size() < 4800; ++f) m.push_back(o[2 * f]);
        }
        return std::array<double, 3>{toneAmp(m, 60), toneAmp(m, 1000), toneAmp(m, 10000)};
    };
    const auto chord = tonesTrack({60.0, 1000.0, 10000.0}, 0.2);
    std::array<double, 3> base{};
    {
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        base = measure(e);
        CHECK(std::fabs(base[0] - 0.2) < 0.004 && std::fabs(base[1] - 0.2) < 0.004 && std::fabs(base[2] - 0.2) < 0.004,
              "the measuring rig reads the three test tones correctly (0.2 each)");
    }
    {   // kills
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setEqKill(0, DjMixerCore::kEqLow, true);
        const auto a = measure(e);
        CHECK(dbRatio(a[0], base[0]) < -40 && std::fabs(dbRatio(a[1], base[1])) < 0.3 && std::fabs(dbRatio(a[2], base[2])) < 0.3,
              "kill LOW: the bass is gone (>40 dB down), mids and highs untouched");
    }
    {
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setEqKill(0, DjMixerCore::kEqMid, true);
        const auto a = measure(e);
        CHECK(dbRatio(a[1], base[1]) < -22 && std::fabs(dbRatio(a[0], base[0])) < 0.5 && std::fabs(dbRatio(a[2], base[2])) < 0.5,
              "kill MID: the middle is gone (>22 dB down at 1 kHz), bass and treble untouched");
    }
    {
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setEqKill(0, DjMixerCore::kEqHigh, true);
        const auto a = measure(e);
        CHECK(dbRatio(a[2], base[2]) < -40 && std::fabs(dbRatio(a[1], base[1])) < 0.6 && std::fabs(dbRatio(a[0], base[0])) < 0.2,
              "kill HIGH: the treble is gone (>40 dB down), mids and bass untouched");
    }
    {   // un-kill restores, and the network is flat at unity
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setEqKill(0, DjMixerCore::kEqLow, true);
        measure(e);
        e.setEqKill(0, DjMixerCore::kEqLow, false);
        const auto a = measure(e);
        CHECK(std::fabs(dbRatio(a[0], base[0])) < 0.1 && std::fabs(dbRatio(a[1], base[1])) < 0.1 && std::fabs(dbRatio(a[2], base[2])) < 0.1,
              "un-kill restores the band, and the engaged network is flat (all three tones within 0.1 dB of untouched)");
    }
    {   // boost / cut
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setEqGain(0, DjMixerCore::kEqLow, 6.0f);
        e.setEqGain(0, DjMixerCore::kEqHigh, -26.0f);
        const auto a = measure(e);
        CHECK(std::fabs(dbRatio(a[0], base[0]) - 6.0) < 0.8, "low +6 dB reads about +6 dB");
        CHECK(std::fabs(dbRatio(a[2], base[2]) + 26.0) < 1.5, "high -26 dB reads about -26 dB");
        e.setEqGain(0, DjMixerCore::kEqLow, 99.0f);
        e.setEqGain(0, DjMixerCore::kEqHigh, -99.0f);
        const auto b = measure(e);
        CHECK(std::fabs(dbRatio(b[0], base[0]) - 6.0) < 0.8 && std::fabs(dbRatio(b[2], base[2]) + 26.0) < 1.5, "out-of-range gains are clamped to +6 / -26 dB");
    }
    {   // each deck has its own EQ
        DjMixerCore e;
        const auto lowAndHigh = tonesTrack({60.0, 10000.0}, 0.2);
        const auto mid = tonesTrack({1000.0}, 0.2);
        e.loadTrack(0, lowAndHigh.data(), lowAndHigh.size(), kSr, 2);
        e.loadTrack(1, mid.data(), mid.size(), kSr, 2);
        e.setEqKill(0, DjMixerCore::kEqLow, true);
        const auto a = measure(e);
        CHECK(dbRatio(a[0], base[0]) < -40 && std::fabs(dbRatio(a[1], base[1])) < 0.01 && std::fabs(dbRatio(a[2], base[2])) < 0.3,
              "EQ is per deck: killing deck A's bass leaves deck B's signal exactly alone");
    }
    {   // the EQ settings survive loading the next track
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setEqKill(0, DjMixerCore::kEqLow, true);
        measure(e);
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        const auto a = measure(e);
        CHECK(dbRatio(a[0], base[0]) < -40, "a new track on the deck keeps the EQ settings (the bass is still killed)");
    }
    {   // no click when the EQ first engages, or when a kill lands
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 10; ++i) pull(e);
        e.setEqGain(0, DjMixerCore::kEqLow, 0.5f);  // a tiny change: it only engages the chain
        std::vector<float> a;
        for (int i = 0; i < 30; ++i) { const auto o = pull(e); for (int f = 0; f < kBlock; ++f) a.push_back(o[2 * f]); }
        CHECK(maxStepOf(a) < 0.012, "the first use of the EQ does not click (the filter chain fades in)");
        e.setEqKill(0, DjMixerCore::kEqLow, true);
        std::vector<float> k;
        for (int i = 0; i < 20; ++i) { const auto o = pull(e); for (int f = 0; f < kBlock; ++f) k.push_back(o[2 * f]); }
        float tail = 0;
        for (size_t i = k.size() - 256; i < k.size(); ++i) tail = std::max(tail, std::fabs(k[i]));
        CHECK(maxStepOf(k) < 0.015 && tail < 0.05f, "a kill ramps out without a click, and the bass is gone by the end");
    }
    {   // sweep filter
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setFilter(0, -0.8f);  // low-pass ~240 Hz
        const auto a = measure(e);
        CHECK(std::fabs(dbRatio(a[0], base[0])) < 1.0 && dbRatio(a[1], base[1]) < -18 && dbRatio(a[2], base[2]) < -40,
              "filter left (low-pass ~240 Hz): bass passes, 1 kHz is -18 dB or more, 10 kHz is gone");
        e.setFilter(0, 0.8f);  // high-pass ~2.4 kHz
        const auto b = measure(e);
        CHECK(dbRatio(b[0], base[0]) < -50 && dbRatio(b[1], base[1]) < -10 && std::fabs(dbRatio(b[2], base[2])) < 1.5,
              "filter right (high-pass ~2.4 kHz): bass is gone, 1 kHz is down, treble passes");
        e.setFilter(0, 0.0f);
        const auto c = measure(e);
        CHECK(std::fabs(dbRatio(c[0], base[0])) < 0.1 && std::fabs(dbRatio(c[1], base[1])) < 0.1 && std::fabs(dbRatio(c[2], base[2])) < 0.1,
              "filter back to the middle: all three tones are back at full level");
        e.setFilter(0, 99.0f);
        e.setFilter(0, std::nanf(""));
        CHECK(!allZero(pull(e)), "an out-of-range or NaN filter value is handled (clamped / ignored)");
    }
    {   // sweeping the filter does not click
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 440.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 10; ++i) pull(e);
        e.setFilter(0, -1.0f);
        std::vector<float> a;
        for (int i = 0; i < 80; ++i) { const auto o = pull(e); for (int f = 0; f < kBlock; ++f) a.push_back(o[2 * f]); }
        CHECK(maxStepOf(a) < 0.06, "a full filter sweep from open to 80 Hz does not click");
    }
    {   // an untouched deck is still bit-exact; chunking is invisible
        DjMixerCore a, b;
        auto src = sineHz(4 * kSr, 440.0, 0.5);
        a.loadTrack(0, src.data(), src.size(), kSr, 2);
        b.loadTrack(0, src.data(), src.size(), kSr, 2);
        std::vector<float> big(4096 * 2);
        a.render(big.data(), 4096);  // two internal chunks
        double err = 0;
        for (int blk = 0; blk < 16; ++blk) {
            const auto o = pull(b);
            for (int f = 0; f < kBlock * 2; ++f) err = std::max(err, static_cast<double>(std::fabs(o[f] - big[blk * kBlock * 2 + f])));
        }
        CHECK(err < 1e-6, "rendering 4096 frames in one call equals 16 calls of 256 (the chunking is invisible)");
        std::vector<float> huge(5000 * 2);
        DjMixerCore c;
        c.loadTrack(0, src.data(), src.size(), kSr, 2);
        c.render(huge.data(), 5000);
        bool fine = true;
        for (float v : huge) if (!std::isfinite(v)) fine = false;
        CHECK(fine, "a 5000-frame render (more than one chunk, not a multiple) is fine");
    }
    {   // abuse: random settings under a loud chord; also bad inputs
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.loadTrack(1, chord.data(), chord.size(), kSr, 2);
        uint32_t rng = 12345;
        auto next = [&rng]() { rng = rng * 1664525u + 1013904223u; return static_cast<float>((rng >> 8) & 0xFFFF) / 65535.0f; };
        bool safe = true;
        for (int i = 0; i < 3000; ++i) {
            const int deck = static_cast<int>(next() * 2) % 2, band = static_cast<int>(next() * 3) % 3;
            if (i % 3 == 0) e.setEqGain(deck, band, next() * 40.0f - 30.0f);
            if (i % 7 == 0) e.setEqKill(deck, band, next() > 0.5f);
            if (i % 5 == 0) e.setFilter(deck, next() * 2.0f - 1.0f);
            for (float v : pull(e)) if (!std::isfinite(v) || std::fabs(v) > 1.0f) safe = false;
        }
        CHECK(safe, "3000 random EQ / kill / filter changes on two decks: output always finite and within full scale");
    }
    {   // bad input must change nothing at all (a fresh engine: the random run above may legitimately have killed everything)
        DjMixerCore e;
        e.loadTrack(0, chord.data(), chord.size(), kSr, 2);
        e.setEqGain(9, 0, 3.0f); e.setEqGain(0, 7, 3.0f); e.setEqGain(0, -1, 3.0f); e.setEqGain(0, 0, std::nanf(""));
        e.setEqKill(5, 0, true); e.setEqKill(0, 5, true); e.setFilter(-3, 0.5f); e.setFilter(0, std::nanf(""));
        const auto a = measure(e);
        CHECK(std::fabs(dbRatio(a[0], base[0])) < 0.001 && std::fabs(dbRatio(a[1], base[1])) < 0.001 && std::fabs(dbRatio(a[2], base[2])) < 0.001,
              "bad deck / band indices and NaN change nothing at all");
    }

    std::printf("\n=== new in PP3a: loops ===\n");
    {   // the loop region holds the playhead
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 400; ++i) pull(e);
        const double p = stateOf(e, 0).pos;
        e.setLoop(0, p, 0.5);
        double minPos = 1e9, maxPos = 0, prev = stateOf(e, 0).pos;
        int wraps = 0;
        for (int i = 0; i < 400; ++i) {
            pull(e);
            const double q = stateOf(e, 0).pos;
            if (q < prev - 0.1) ++wraps;
            minPos = std::min(minPos, q);
            maxPos = std::max(maxPos, q);
            prev = q;
        }
        CHECK(minPos >= p - 1e-9 && maxPos < p + 0.5, "loop: the playhead stays inside the 0.5 s loop region");
        CHECK(wraps >= 3, "loop: it keeps wrapping round (3+ times in 2 seconds)");
        CHECK(stateOf(e, 0).loop == 1.0, "loop: the deck reports looping");
    }
    {   // no click at the wrap, even when the loop length is NOT a whole number of waveform cycles
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 400; ++i) pull(e);
        e.setLoop(0, stateOf(e, 0).pos, 0.5003);  // 24014 frames: 50.03 cycles
        std::vector<float> left;
        for (int i = 0; i < 400; ++i) { const auto o = pull(e); for (int f = 0; f < kBlock; ++f) left.push_back(o[2 * f]); }
        CHECK(maxStepOf(left) < 0.02, "loop: no click at the wrap (largest sample-to-sample step stays at the waveform's own slope)");
    }
    {   // inside the loop the audio is the source, unchanged
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 400; ++i) pull(e);
        const double s = stateOf(e, 0).pos * kSr;
        e.setLoop(0, s / kSr, 0.5);
        double err = -1;
        for (int i = 0; i < 200 && err < 0; ++i) {
            const double p0 = stateOf(e, 0).pos * kSr;
            const bool midLoop = p0 >= s + 10 && p0 + kBlock < s + 24000 - 240;
            const auto o = pull(e);
            if (midLoop) {
                err = 0;
                for (int f = 0; f < kBlock; ++f) err = std::max(err, std::fabs(o[2 * f] - lerpAt(src, p0 + f)));
            }
        }
        CHECK(err >= 0 && err < 1e-5, "loop: away from the wrap, the output is the source exactly");
    }
    {   // the wrap itself: the exact equal-power crossfade, then the start of the loop
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 400; ++i) pull(e);
        const double P = stateOf(e, 0).pos * kSr;
        const double S = P - 4800.0, E = P + 100.0, len = E - S;
        e.setLoop(0, S / kSr, len / kSr);
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < 100; ++f) {
            const double t = (P + f - (E - 240.0)) / 240.0;
            const double expected = std::cos(t * M_PI / 2) * lerpAt(src, P + f) + std::sin(t * M_PI / 2) * lerpAt(src, P + f - len);
            err = std::max(err, std::fabs(o[2 * f] - expected));
        }
        CHECK(err < 1e-4, "loop: the last 5 ms before the wrap are the exact equal-power blend of the loop end and the audio before the loop start");
        double err2 = 0;
        for (int f = 100; f < kBlock; ++f) err2 = std::max(err2, std::fabs(o[2 * f] - lerpAt(src, S + (f - 100))));
        CHECK(err2 < 1e-4, "loop: right after the wrap it plays from the loop start");
    }
    {   // leaving the loop
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 400; ++i) pull(e);
        const double p = stateOf(e, 0).pos;
        e.setLoop(0, p, 0.5);
        for (int i = 0; i < 20; ++i) pull(e);
        e.clearLoop(0);
        CHECK(stateOf(e, 0).loop == 0.0, "OUT: the deck stops reporting a loop");
        for (int i = 0; i < 200; ++i) pull(e);
        CHECK(stateOf(e, 0).pos > p + 0.5, "OUT: playback carries on past the old loop end");
    }
    {   // seeking out of the loop leaves it; seeking inside keeps it
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 400; ++i) pull(e);
        const double p = stateOf(e, 0).pos;
        e.setLoop(0, p, 0.5);
        e.seek(0, p + 0.25);
        CHECK(stateOf(e, 0).loop == 1.0, "seeking inside the loop keeps it");
        e.seek(0, p + 1.0);
        CHECK(stateOf(e, 0).loop == 0.0, "seeking outside the loop leaves it");
    }
    {   // loop + reverse
        DjMixerCore e;
        auto src = sineHz(8 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        for (int i = 0; i < 400; ++i) pull(e);
        const double p = stateOf(e, 0).pos;
        e.setLoop(0, p, 0.5);
        for (int i = 0; i < 20; ++i) pull(e);
        e.setReverse(0, true);
        double minPos = 1e9, maxPos = 0;
        bool finite = true;
        for (int i = 0; i < 300; ++i) {
            for (float v : pull(e)) if (!std::isfinite(v)) finite = false;
            const double q = stateOf(e, 0).pos;
            minPos = std::min(minPos, q);
            maxPos = std::max(maxPos, q);
        }
        CHECK(finite && minPos >= p - 0.01 && maxPos < p + 0.5 + 0.01, "loop + reverse: the playhead wraps the other way and stays inside the loop");
    }
    {   // refused / clamped / reset
        DjMixerCore e;
        auto src = sineHz(4 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.setLoop(0, 1.0, 0.001);
        CHECK(stateOf(e, 0).loop == 0.0, "a loop shorter than 20 ms is refused");
        e.setLoop(0, 99.0, 1.0);
        CHECK(stateOf(e, 0).loop == 0.0, "a loop starting past the end of the track is refused");
        e.setLoop(0, 3.5, 5.0);
        CHECK(stateOf(e, 0).loop == 1.0, "a loop running past the end is shortened to fit");
        e.seek(0, 3.6);  // the playhead has to be inside a loop for the loop to hold it
        for (int i = 0; i < 300; ++i) pull(e);
        CHECK(stateOf(e, 0).loop == 1.0 && stateOf(e, 0).playing == 1.0 && stateOf(e, 0).pos >= 3.5 && stateOf(e, 0).pos < 4.0, "...and it loops inside the track instead of running off the end");
        e.setLoop(9, 1.0, 1.0); e.setLoop(0, std::nan(""), 1.0); e.setLoop(0, 1.0, INFINITY); e.clearLoop(-1);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        CHECK(stateOf(e, 0).loop == 0.0, "loading a new track clears the loop (and bad inputs did no harm)");
        e.setLoop(0, 1.0, 0.5);
        e.stopAll();
        CHECK(stateOf(e, 0).loop == 0.0, "stopAll clears the loop");
    }
    {   // a loop at the very start of the track has no audio before it to blend with: it must still work
        DjMixerCore e;
        auto src = sineHz(4 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        e.pause(0); pull(e); pull(e);
        e.seek(0, 0.0);
        e.setLoop(0, 0.0, 0.25);
        e.play(0);
        bool finite = true;
        for (int i = 0; i < 200; ++i) for (float v : pull(e)) if (!std::isfinite(v)) finite = false;
        CHECK(finite && stateOf(e, 0).pos < 0.26, "a loop starting at 0:00 works (hard wrap: there is nothing earlier to blend with)");
    }

    std::printf("\n=== new in 11b: the waveform a deck keeps for the screen ===\n");
    {
        DjMixerCore e;
        CHECK(e.getWaveform(0).empty() && e.getWaveform(1).empty() && e.getWaveform(9).empty() && e.getWaveform(-1).empty(),
              "an empty deck (or a bad deck index) has no waveform");
        auto src = sineHz(6 * kSr, 100.0, 0.5);
        e.loadTrack(0, src.data(), src.size(), kSr, 2);
        const auto w = e.getWaveform(0);
        CHECK(w.size() == 300 * 2 && DjMixerCore::kWaveformBucketsPerSecond == 50, "a 6 s track -> 300 buckets at 50 per second");
        CHECK(std::fabs(w[2 * 100] - 0.5f) < 0.002f && std::fabs(w[2 * 100 + 1] - 0.5f / std::sqrt(2.0f)) < 0.003f, "...holding the track's real peak and rms");
        CHECK(e.getWaveform(1).empty(), "the other deck is still empty");
        e.loadTrack(0, sineHz(2 * kSr, 100.0, 0.25).data(), 2 * kSr * 2, kSr, 2);
        CHECK(e.getWaveform(0).size() == 100 * 2, "loading another track replaces the waveform");
        e.stopAll();
        CHECK(e.getWaveform(0).empty(), "stopAll clears it");
    }
    {   // resampled sources: the waveform is of what plays (48 kHz), so its length is in track seconds
        DjMixerCore e;
        std::vector<float> mono(static_cast<size_t>(24000) * 4);
        for (size_t i = 0; i < mono.size(); ++i) mono[i] = static_cast<float>(0.4 * std::sin(2.0 * M_PI * 220.0 * static_cast<double>(i) / 24000.0));
        e.loadTrack(0, mono.data(), mono.size(), 24000, 1);
        const auto w = e.getWaveform(0);
        CHECK(w.size() == 200 * 2 && std::fabs(w[2 * 50] - 0.4f) < 0.005f, "a 4 s mono 24 kHz track -> 200 buckets, peak 0.4 (length is in TRACK seconds)");
    }

    std::printf("\n=== new in 11c: level meters ===\n");
    auto levels = [](DjMixerCore &e) {
        std::array<double, DjMixerCore::kLevelValueCount> v{};
        e.getLevels(v.data());
        return v;
    };
    {
        DjMixerCore e;
        for (int i = 0; i < 5; ++i) pull(e);
        const auto v = levels(e);
        bool zero = true;
        for (double x : v) if (x != 0.0) zero = false;
        CHECK(zero && DjMixerCore::kLevelValueCount == 7, "an idle engine reads all zeros (7 values)");
    }
    {   // a steady signal reads its true level, per deck and in the master
        DjMixerCore e;
        auto dc = makeDc(10 * kSr, 0.5f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        for (int i = 0; i < 20; ++i) pull(e);
        const auto v = levels(e);
        CHECK(std::fabs(v[0] - 0.5) < 1e-6 && std::fabs(v[1] - 0.5) < 1e-6 && v[2] == 0.0 && v[3] == 0.0 &&
              std::fabs(v[4] - 0.5) < 1e-6 && std::fabs(v[5] - 0.5) < 1e-6 && v[6] == 0.0,
              "deck 0 at 0.5: its meter reads 0.5 in both channels, deck 1 reads 0, the master reads 0.5, no clip");
    }
    {   // each channel is metered separately
        DjMixerCore e;
        std::vector<float> st(static_cast<size_t>(10) * kSr * 2);
        for (size_t i = 0; i < st.size() / 2; ++i) { st[2 * i] = 0.2f; st[2 * i + 1] = 0.8f; }
        e.loadTrack(1, st.data(), st.size(), kSr, 2);
        for (int i = 0; i < 20; ++i) pull(e);
        const auto v = levels(e);
        CHECK(std::fabs(v[2] - 0.2) < 1e-6 && std::fabs(v[3] - 0.8) < 1e-6 && std::fabs(v[4] - 0.2) < 1e-6 && std::fabs(v[5] - 0.8) < 1e-6,
              "left 0.2 / right 0.8 on deck 1: the two channels read separately");
    }
    {   // post-fader: volume and the crossfader
        DjMixerCore e;
        auto dc = makeDc(10 * kSr, 0.5f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        e.setGain(0, 0.5f);
        for (int i = 0; i < 700; ++i) pull(e);  // a peak meter falls slowly: let the old, higher peak die away
        CHECK(std::fabs(levels(e)[0] - 0.25) < 1e-4, "deck volume 0.5: the meter reads 0.25 (it is measured after the fader)");
        e.setGain(0, 1.0f);
        e.setCrossfader(1.0f, DjMixerCore::kCurveLinear);  // hard to deck B: deck A is silent in the mix
        for (int i = 0; i < 900; ++i) pull(e);
        const auto v = levels(e);
        CHECK(v[0] < 0.001 && v[4] < 0.001, "crossfaded all the way out: deck A's meter and the master fall to nothing");
    }
    {   // the fall-back: 0.5 s time constant
        DjMixerCore e;
        auto dc = makeDc(10 * kSr, 0.5f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        for (int i = 0; i < 20; ++i) pull(e);
        e.pause(0);
        pull(e);
        const double start = levels(e)[0];
        for (int i = 0; i < 94; ++i) pull(e);  // about 0.5 s
        const double after = levels(e)[0];
        CHECK(start > 0.45 && std::fabs(after / start - std::exp(-1.0)) < 0.06, "after the deck stops, the meter falls to about 37% in 0.5 s");
        for (int i = 0; i < 500; ++i) pull(e);
        CHECK(levels(e)[0] < 0.005, "...and is down to nothing a few seconds later");
    }
    {   // clipping: two loud decks sum past 1.0, the limiter hides it, the meter does not
        DjMixerCore e;
        auto dc = makeDc(10 * kSr, 0.8f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        e.loadTrack(1, dc.data(), dc.size(), kSr, 2);
        for (int i = 0; i < 20; ++i) pull(e);
        const auto out = pull(e);
        const auto v = levels(e);
        float outPeak = 0;
        for (float x : out) outPeak = std::max(outPeak, std::fabs(x));
        CHECK(outPeak <= 1.0f && std::fabs(v[4] - 1.6) < 1e-4 && v[6] == 1.0,
              "two decks at 0.8: the output is limited to 1.0, but the master meter reads the true 1.6 and the clip flag is lit");
        e.pause(0); e.pause(1);
        for (int i = 0; i < 100; ++i) pull(e);  // about 0.53 s
        CHECK(levels(e)[6] == 1.0, "the clip flag stays lit for a moment after the peak (half a second later: still on)");
        for (int i = 0; i < 120; ++i) pull(e);  // about 1.17 s after
        CHECK(levels(e)[6] == 0.0, "...and goes out after a second");
    }
    {   // sound effects are in the master but belong to no deck
        DjMixerCore e;
        e.prepareSfxPads();
        e.triggerSfxPad(sfx::kLaser);
        for (int i = 0; i < 4; ++i) pull(e);
        const auto v = levels(e);
        CHECK(v[0] == 0.0 && v[2] == 0.0 && v[4] > 0.1, "a sound effect shows on the master meter and on neither deck's");
    }
    {   // the meter sees the EQ
        DjMixerCore e;
        auto bass = sineHz(10 * kSr, 60.0, 0.5);
        e.loadTrack(0, bass.data(), bass.size(), kSr, 2);
        for (int i = 0; i < 20; ++i) pull(e);
        const double before = levels(e)[0];
        e.setEqKill(0, DjMixerCore::kEqLow, true);
        for (int i = 0; i < 700; ++i) pull(e);
        CHECK(before > 0.45 && levels(e)[0] < 0.02, "killing the bass on a bass tone: the deck meter drops to nothing (it is measured after the EQ)");
    }
    {   // reset, and block size must not matter
        DjMixerCore e;
        auto dc = makeDc(10 * kSr, 0.5f);
        e.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        for (int i = 0; i < 20; ++i) pull(e);
        e.stopAll();
        const auto v = levels(e);
        bool zero = true;
        for (double x : v) if (x != 0.0) zero = false;
        CHECK(zero, "stopAll resets every meter");
        DjMixerCore big;
        big.loadTrack(0, dc.data(), dc.size(), kSr, 2);
        std::vector<float> buffer(4096 * 2);
        big.render(buffer.data(), 4096);
        CHECK(std::fabs(levels(big)[0] - 0.5) < 1e-6, "a 4096-frame render (several internal chunks) reads the same level");
    }

    std::printf("\n=== new for the mix renderer: loadPreparedTrack ===\n");
    {
        DjMixerCore e;
        auto src = sineHz(6 * kSr, 100.0, 0.5);
        std::vector<float> copy = src;
        CHECK(e.loadPreparedTrack(0, std::move(copy), 2.0, true, false) && copy.empty(), "it takes the audio over (the caller's vector is left empty - no copy)");
        CHECK(std::fabs(stateOf(e, 0).pos - 2.0) < 1e-9 && stateOf(e, 0).playing == 1.0, "...starts at 2.0 s and is playing");
        const auto o = pull(e);
        double err = 0;
        for (int f = 0; f < kBlock; ++f) err = std::max(err, static_cast<double>(std::fabs(o[2 * f] - src[2 * (2 * kSr + f)])));
        CHECK(err < 1e-6, "...and the very first block is the song from 2.0 s at full level (no fade-in, no glide)");
        double a[DjMixerCore::kAnalysisValuesPerDeck];
        e.getTrackAnalysis(0, a);
        CHECK(a[0] == 0.0 && e.getWaveform(0).empty(), "analyze = false: no tempo analysis and no waveform were computed");
    }
    {
        DjMixerCore e;
        auto src = sineHz(6 * kSr, 100.0, 0.5);
        e.loadPreparedTrack(1, std::vector<float>(src), 1.0, false, false);
        for (int i = 0; i < 4; ++i) CHECK(allZero(pull(e)) || i > 0, "loaded paused: silent");
        CHECK(stateOf(e, 1).playing == 0.0 && std::fabs(stateOf(e, 1).pos - 1.0) < 1e-9, "...parked at 1.0 s, not playing");
        e.play(1);
        for (int i = 0; i < 10; ++i) pull(e);
        CHECK(stateOf(e, 1).pos > 1.0, "play() then runs it from there");
    }
    {
        DjMixerCore e;
        auto src = sineHz(2 * kSr, 100.0, 0.5);
        CHECK(!e.loadPreparedTrack(5, std::vector<float>(src), 0.0, true, false), "a bad deck index is refused");
        CHECK(!e.loadPreparedTrack(0, std::vector<float>(), 0.0, true, false), "an empty buffer is refused");
        CHECK(!e.loadPreparedTrack(0, std::vector<float>(3, 0.1f), 0.0, true, false), "an odd-length (not whole stereo frames) buffer is refused");
        CHECK(!e.loadPreparedTrack(0, std::vector<float>(src), std::nanf(""), true, false), "a NaN start is refused");
        CHECK(stateOf(e, 0).dur == 0.0, "...and none of those loaded anything");
        CHECK(e.loadPreparedTrack(0, std::vector<float>(src), 999.0, false, false) && stateOf(e, 0).pos < 2.0 && stateOf(e, 0).pos > 1.99, "a start past the end is clamped to just inside the track");
        CHECK(e.loadPreparedTrack(0, std::vector<float>(src), -5.0, false, false) && stateOf(e, 0).pos == 0.0, "a negative start is clamped to the beginning");
        CHECK(e.loadPreparedTrack(0, std::vector<float>(src), 0.0, true, true), "analyze = true still works through this path");
        CHECK(e.getWaveform(0).size() == 100 * 2, "...and fills in the waveform");
    }

    std::printf("\n=== deck effects in the engine ===\n");
    {
        char message[200];
        auto fmt = [&message](const char *f, double a) { std::snprintf(message, sizeof message, f, a); return static_cast<const char *>(message); };
        auto burstTrack = [&](int totalFrames) {
            std::vector<float> t(static_cast<size_t>(totalFrames) * 2, 0.0f);
            const auto burst = sineHz(4800, 440.0, 0.5);  // 0.1 s of sound, then silence
            std::copy(burst.begin(), burst.end(), t.begin());
            return t;
        };
        auto renderSeconds = [](DjMixerCore &e, double seconds) {
            std::vector<float> all;
            const int blocks = static_cast<int>(seconds * kSr / kBlock);
            for (int i = 0; i < blocks; ++i) { const auto b = pull(e); all.insert(all.end(), b.begin(), b.end()); }
            return all;
        };
        auto rmsBetween = [](const std::vector<float> &v, double fromS, double toS) {
            double sum = 0; size_t n = 0;
            for (size_t i = static_cast<size_t>(fromS * kSr); i < static_cast<size_t>(toS * kSr) && 2 * i < v.size(); ++i) { sum += static_cast<double>(v[2 * i]) * v[2 * i]; ++n; }
            return n ? std::sqrt(sum / static_cast<double>(n)) : 0.0;
        };
        auto prepare = [&](DjMixerCore &e, int deck) {
            const auto track = burstTrack(6 * kSr);
            e.loadTrack(deck, track.data(), track.size(), kSr, 2);
            e.setCrossfader(deck == 0 ? 0.0f : 1.0f, DjMixerCore::kCurveLinear);
        };

        {
            DjMixerCore withFx, plain;
            prepare(withFx, 0); prepare(plain, 0);
            withFx.setEffect(0, 0, 0.2f, 0.8f, true);   // echo, 0.2 s
            const auto y = renderSeconds(withFx, 1.0), r = renderSeconds(plain, 1.0);
            CHECK(rmsBetween(r, 0.22, 0.28) == 0.0 && rmsBetween(y, 0.22, 0.28) > 0.05,
                  "an echo of 0.2 s: a 0.1 s burst is heard again at 0.2-0.3 s (without the effect that moment is silent)");
            bool sameBefore = true;
            for (size_t i = 0; i < static_cast<size_t>(0.15 * kSr) * 2; ++i) if (y[i] != r[i]) sameBefore = false;
            CHECK(sameBefore, "...and before the first echo arrives the sound is bit-exact the same as without the effect");
        }
        {
            DjMixerCore off, plain;
            prepare(off, 0); prepare(plain, 0);
            off.setEffect(0, 1, 0.9f, 1.0f, false);   // a reverb that is set up but not switched on
            CHECK(renderSeconds(off, 1.0) == renderSeconds(plain, 1.0), "an effect that is set up but switched off changes nothing (bit-exact)");
        }
        {   // pausing must not cut the echoes
            DjMixerCore e;
            prepare(e, 0);
            e.setEffect(0, 0, 0.3f, 0.9f, true);
            renderSeconds(e, 0.15);
            e.pause(0);
            const auto after = renderSeconds(e, 2.0);
            double tailLevel[DjMixerCore::kLevelValueCount];
            e.getLevels(tailLevel);
            CHECK(rmsBetween(after, 0.5, 0.6) > 0.02, fmt("the deck is paused at 0.15 s, yet the echo due at 0.6 s still sounds (%.3f rms)", rmsBetween(after, 0.5, 0.6)));
            renderSeconds(e, 25.0);
            CHECK(allZero(pull(e)), "the tail dies away completely, and then the output is exactly silent again");
        }
        {   // pulling the fader away must not cut them either
            DjMixerCore e;
            prepare(e, 0);
            e.setEffect(0, 0, 0.2f, 0.9f, true);
            renderSeconds(e, 0.12);
            e.setCrossfader(1.0f, DjMixerCore::kCurveLinear);   // deck A's fader goes to nothing
            const auto after = renderSeconds(e, 1.0);
            CHECK(rmsBetween(after, 0.3, 0.38) > 0.02, fmt("the crossfader is pulled away at 0.12 s, the echo due at 0.4 s is still heard (%.3f rms)", rmsBetween(after, 0.3, 0.38)));
        }
        {   // the other deck is not touched
            DjMixerCore a, b;
            prepare(a, 1); prepare(b, 1);
            a.setEffect(0, 1, 0.9f, 1.0f, true);       // reverb on deck A, which has no song
            CHECK(renderSeconds(a, 1.0) == renderSeconds(b, 1.0), "an effect on deck A (no song) leaves deck B's sound bit-exact");
        }
        {   // stopAll
            DjMixerCore e;
            prepare(e, 0);
            e.setEffect(0, 1, 0.9f, 1.0f, true);
            renderSeconds(e, 0.3);
            e.stopAll();
            CHECK(allZero(pull(e)) && allZero(pull(e)), "stopAll silences the effect tail at once");
        }
        {   // bad calls
            DjMixerCore e;
            prepare(e, 0);
            e.setEffect(-1, 0, 0.2f, 0.5f, true);
            e.setEffect(2, 0, 0.2f, 0.5f, true);
            e.setEffect(0, 77, std::nanf(""), std::nanf(""), true);
            const auto y = renderSeconds(e, 0.5);
            bool finite = true;
            for (float v : y) if (!std::isfinite(v)) finite = false;
            CHECK(finite, "a bad deck index, an unknown effect and NaN values are ignored safely");
        }
    }

    std::printf("\n=== eject (unloadTrack) ===\n");
    {
        char message[200];
        auto fmt = [&message](const char *f, double a) { std::snprintf(message, sizeof message, f, a); return static_cast<const char *>(message); };
        const auto tone = sineHz(4 * kSr, 440.0, 0.5);
        {
            DjMixerCore e;
            e.loadTrack(0, tone.data(), tone.size(), kSr, 2);
            e.setCrossfader(0.0f, DjMixerCore::kCurveLinear);
            for (int i = 0; i < 10; ++i) pull(e);
            CHECK(!allZero(pull(e)), "a deck with a song makes sound");
            e.unloadTrack(0);
            CHECK(allZero(pull(e)) && allZero(pull(e)), "after eject the deck is silent at once");
            CHECK(stateOf(e, 0).dur == 0.0 && stateOf(e, 0).pos == 0.0 && stateOf(e, 0).playing == 0.0, "...and reports no song: length 0, position 0, not playing");
            double analysis[DjMixerCore::kAnalysisValuesPerDeck];
            e.getTrackAnalysis(0, analysis);
            CHECK(e.getWaveform(0).empty() && analysis[0] == 0.0, "...with no waveform and no tempo left over");
            e.loadTrack(0, tone.data(), tone.size(), kSr, 2);
            for (int i = 0; i < 10; ++i) pull(e);
            CHECK(!allZero(pull(e)) && stateOf(e, 0).dur > 3.9, "a new song can be loaded onto the ejected deck and plays");
        }
        {   // the other deck does not notice
            DjMixerCore a, b;
            a.loadTrack(1, tone.data(), tone.size(), kSr, 2);
            b.loadTrack(1, tone.data(), tone.size(), kSr, 2);
            a.loadTrack(0, tone.data(), tone.size(), kSr, 2);
            a.setCrossfader(0.5f, DjMixerCore::kCurveEqualPower);
            b.setCrossfader(0.5f, DjMixerCore::kCurveEqualPower);
            for (int i = 0; i < 4; ++i) { pull(a); pull(b); }
            a.unloadTrack(0);
            pull(a); pull(b);   // the ejected deck's own fade-out block
            bool same = true;
            for (int i = 0; i < 20; ++i) if (pull(a) != pull(b)) same = false;
            CHECK(same, "ejecting deck A leaves deck B's sound bit-exact (20 blocks compared)");
        }
        {   // an echo already in flight keeps ringing
            std::vector<float> burst(static_cast<size_t>(6 * kSr) * 2, 0.0f);
            const auto b = sineHz(4800, 440.0, 0.5);
            std::copy(b.begin(), b.end(), burst.begin());
            DjMixerCore e;
            e.loadTrack(0, burst.data(), burst.size(), kSr, 2);
            e.setCrossfader(0.0f, DjMixerCore::kCurveLinear);
            e.setEffect(0, 0, 0.3f, 0.9f, true);
            for (int i = 0; i < static_cast<int>(0.15 * kSr / kBlock); ++i) pull(e);
            e.unloadTrack(0);
            double sum = 0; size_t n = 0;
            const int blocks = static_cast<int>(1.0 * kSr / kBlock);
            for (int i = 0; i < blocks; ++i) {
                const auto v = pull(e);
                const double t = (0.15 * kSr + (i + 0.5) * kBlock) / kSr;   // seconds from the start
                if (t > 0.55 && t < 0.65) for (size_t f = 0; f < v.size(); f += 2) { sum += static_cast<double>(v[f]) * v[f]; ++n; }
            }
            const double rms = n ? std::sqrt(sum / static_cast<double>(n)) : 0.0;
            CHECK(rms > 0.02, fmt("the deck is ejected at 0.15 s, yet the echo due at 0.6 s still sounds (%.3f rms)", rms));
        }
        {   // bad and repeated calls
            DjMixerCore e;
            e.loadTrack(0, tone.data(), tone.size(), kSr, 2);
            e.unloadTrack(-1);
            e.unloadTrack(2);
            e.unloadTrack(0);
            e.unloadTrack(0);
            e.unloadTrack(1);   // a deck that never had a song
            bool finite = true;
            for (int i = 0; i < 20; ++i) for (float v : pull(e)) if (!std::isfinite(v)) finite = false;
            CHECK(finite && stateOf(e, 0).dur == 0.0, "a bad deck index, ejecting twice, and ejecting an empty deck are all harmless");
        }
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED",
                g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
