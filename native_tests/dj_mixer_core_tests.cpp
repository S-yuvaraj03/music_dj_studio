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

struct State { double pos, dur, playing, rev; };
State stateOf(DjMixerCore &e, int deck) {
    double v[DjMixerCore::kDeckCount * DjMixerCore::kStateValuesPerDeck] = {};
    e.getDeckStates(v);
    const int b = deck * DjMixerCore::kStateValuesPerDeck;
    return {v[b], v[b + 1], v[b + 2], v[b + 3]};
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

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED",
                g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
