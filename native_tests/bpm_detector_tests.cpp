// Unit tests for detectBpm. All signals are generated here (drum-like
// tracks of known tempo), so they run anywhere. Passing these means the
// detector is right on SYNTHETIC drums; real music can still differ.
#include "bpm_detector.h"

#include <chrono>
#include <cmath>
#include <cstdint>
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

struct Lcg {
    uint32_t s = 12345;
    float next() { s = s * 1664525u + 1013904223u; return static_cast<float>((s >> 8) & 0xFFFF) / 32768.0f - 1.0f; }
};

std::vector<float> makeDrumTrack(double bpm, double seconds, double startOffset = 0.0,
                                 double jitter = 0.0, float noiseLevel = 0.0f, bool pad = true) {
    const size_t frames = static_cast<size_t>(seconds * kSr);
    std::vector<float> mix(frames, 0.0f);
    Lcg rng;
    const double period = 60.0 / bpm;
    for (int k = 0; startOffset + k * period < seconds; ++k) {
        double t = startOffset + k * period + jitter * period * rng.next() * 0.5;
        if (t < 0) t = 0;
        const size_t i0 = static_cast<size_t>(t * kSr);
        double phase = 0.0;
        for (size_t i = 0; i < static_cast<size_t>(0.15 * kSr) && i0 + i < frames; ++i) {   // kick
            const double env = std::exp(-static_cast<double>(i) / (0.035 * kSr));
            const double f = 50.0 + 90.0 * std::exp(-static_cast<double>(i) / (0.012 * kSr));
            phase += 2.0 * M_PI * f / kSr;
            mix[i0 + i] += static_cast<float>(0.9 * env * std::sin(phase));
        }
        if (k % 2 == 1) {                                                                  // snare
            for (size_t i = 0; i < static_cast<size_t>(0.08 * kSr) && i0 + i < frames; ++i)
                mix[i0 + i] += 0.5f * rng.next() * static_cast<float>(std::exp(-static_cast<double>(i) / (0.02 * kSr)));
        }
        const size_t h0 = static_cast<size_t>((t + 0.5 * period) * kSr);                    // off-beat hat
        for (size_t i = 0; i < static_cast<size_t>(0.02 * kSr) && h0 + i < frames; ++i)
            mix[h0 + i] += 0.2f * rng.next() * static_cast<float>(std::exp(-static_cast<double>(i) / (0.005 * kSr)));
    }
    std::vector<float> st(frames * 2);
    for (size_t i = 0; i < frames; ++i) {
        float v = mix[i];
        if (pad) {
            const double t = static_cast<double>(i) / kSr;
            v += 0.15f * static_cast<float>((std::sin(2 * M_PI * 220 * t) + std::sin(2 * M_PI * 277.2 * t) + std::sin(2 * M_PI * 330 * t)) / 3.0);
        }
        v += noiseLevel * rng.next();
        st[2 * i] = v;
        st[2 * i + 1] = v;
    }
    return st;
}

BpmResult analyze(const std::vector<float> &st) { return detectBpm(st.data(), st.size() / 2, kSr); }

double circularDistance(double a, double b, double period) {
    double d = std::fmod(std::fabs(a - b), period);
    return d > period / 2 ? period - d : d;
}

char g_msg[160];
const char *fmt(const char *format, double a, double b = 0, double c = 0) {
    std::snprintf(g_msg, sizeof g_msg, format, a, b, c);
    return g_msg;
}
}  // namespace

int main() {
    std::printf("=== tempos inside the reporting window (75..150 BPM): exact ===\n");
    for (double bpm : {75.0, 78.0, 80.0, 85.0, 90.0, 95.0, 100.0, 105.0, 110.0, 115.0, 120.0, 126.0, 128.0, 130.0, 135.0, 140.0, 145.0, 149.0}) {
        const BpmResult r = analyze(makeDrumTrack(bpm, 40));
        CHECK(std::fabs(r.bpm - bpm) < 0.1 && r.confidence >= 0.9, fmt("drums at %.0f BPM -> %.2f", bpm, r.bpm));
    }
    {
        const BpmResult r = analyze(makeDrumTrack(127.5, 40));
        CHECK(std::fabs(r.bpm - 127.5) < 0.1, "fractional tempo 127.5 -> within 0.1");
    }

    std::printf("\n=== octave folding: >=150 is reported at half, <75 at double ===\n");
    for (double bpm : {150.0, 155.0, 160.0, 174.0}) {
        const BpmResult r = analyze(makeDrumTrack(bpm, 40));
        CHECK(std::fabs(r.bpm - bpm / 2) < 0.1, fmt("true %.0f -> reported as half (%.2f)", bpm, r.bpm));
    }
    for (double bpm : {60.0, 65.0, 70.0}) {
        const BpmResult r = analyze(makeDrumTrack(bpm, 40));
        CHECK(std::fabs(r.bpm - bpm * 2) < 0.1, fmt("true %.0f -> reported as double (%.2f)", bpm, r.bpm));
    }

    std::printf("\n=== messy but musical input ===\n");
    {
        BpmResult r = analyze(makeDrumTrack(100, 40, 0.0, 0.04));
        CHECK(std::fabs(r.bpm - 100) < 0.2 && r.confidence >= 0.9, "light human timing jitter (4%) -> 100");
        r = analyze(makeDrumTrack(100, 40, 0.0, 0.10));
        CHECK(std::fabs(r.bpm - 100) < 0.5 && r.confidence >= 0.3 && r.confidence < 0.9, "heavy jitter (10%) -> still 100, but with honestly lower confidence");
        r = analyze(makeDrumTrack(128, 40, 0.0, 0.10));
        CHECK(std::fabs(r.bpm - 128) < 0.5, "heavy jitter at 128 -> 128");
        r = analyze(makeDrumTrack(100, 40, 0.0, 0.0, 0.1f));
        CHECK(std::fabs(r.bpm - 100) < 0.1, "with background noise -> 100");
        r = analyze(makeDrumTrack(128, 40, 0.0, 0.0, 0.3f));
        CHECK(std::fabs(r.bpm - 128) < 0.1, "with loud noise -> 128");
        r = analyze(makeDrumTrack(124, 40, 0.0, 0.0, 0.0f, false));
        CHECK(std::fabs(r.bpm - 124) < 0.1, "no harmonic pad -> 124");
        auto quiet = makeDrumTrack(128, 40);
        for (auto &v : quiet) v *= 0.002f;
        r = analyze(quiet);
        CHECK(std::fabs(r.bpm - 128) < 0.1, "very quiet track (level-normalized) -> 128");
    }
    {
        const auto t0 = std::chrono::steady_clock::now();
        const BpmResult r = analyze(makeDrumTrack(124, 300));
        const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        CHECK(std::fabs(r.bpm - 124) < 0.1, "5-minute track -> 124 (analyzes the middle 150 s)");
        CHECK(ms < 3000, fmt("...and takes %.0f ms (limit 3000, so safe on a loading thread)", ms));
    }

    std::printf("\n=== first beat position ===\n");
    for (auto [bpm, offset] : {std::pair<double, double>{120, 0.30}, {100, 0.37}, {128, 0.0}, {90, 0.21}}) {
        const double period = 60.0 / bpm;
        const BpmResult r = analyze(makeDrumTrack(bpm, 40, offset));
        const double err = circularDistance(r.firstBeatSeconds, offset, period);
        CHECK(err < 0.008, fmt("%.0f BPM starting at %.2f s: first beat off by only %.1f ms (circular)", bpm, offset, err * 1000));
    }

    std::printf("\n=== must NOT invent a tempo ===\n");
    {
        std::vector<float> silence(static_cast<size_t>(kSr) * 2 * 30, 0.0f);
        CHECK(analyze(silence).bpm == 0.0, "digital silence -> 0");
        Lcg r;
        std::vector<float> noise(static_cast<size_t>(kSr) * 2 * 30);
        for (auto &v : noise) v = 0.3f * r.next();
        CHECK(analyze(noise).bpm == 0.0, "white noise -> 0");
        std::vector<float> chord(static_cast<size_t>(kSr) * 2 * 30);
        for (size_t i = 0; i < chord.size() / 2; ++i) {
            const double t = static_cast<double>(i) / kSr;
            chord[2 * i] = chord[2 * i + 1] = 0.3f * static_cast<float>(std::sin(2 * M_PI * 220 * t) + std::sin(2 * M_PI * 330 * t));
        }
        CHECK(analyze(chord).bpm == 0.0, "sustained two-tone chord -> 0 (the false positive that started this round of fixes)");
        std::vector<float> hiss(static_cast<size_t>(kSr) * 2 * 30);
        Lcg r2;
        for (size_t i = 0; i < hiss.size() / 2; ++i) {
            const double t = static_cast<double>(i) / kSr;
            hiss[2 * i] = hiss[2 * i + 1] = 0.2f * static_cast<float>(std::sin(2 * M_PI * 440 * t)) + 0.02f * r2.next();
        }
        CHECK(analyze(hiss).bpm == 0.0, "pure tone with hiss -> 0");
        std::vector<float> quietTone(static_cast<size_t>(kSr) * 2 * 30);
        for (size_t i = 0; i < quietTone.size() / 2; ++i)
            quietTone[2 * i] = quietTone[2 * i + 1] = 0.0003f * static_cast<float>(std::sin(2 * M_PI * 440 * i / kSr));
        CHECK(analyze(quietTone).bpm == 0.0, "very quiet pure tone -> 0");
        CHECK(analyze(makeDrumTrack(120, 5)).bpm == 0.0, "a 5-second clip is too short -> 0");
    }

    std::printf("\n=== robustness ===\n");
    {
        CHECK(detectBpm(nullptr, 1000, kSr).bpm == 0.0, "null buffer -> 0, no crash");
        std::vector<float> tiny(2);
        CHECK(detectBpm(tiny.data(), 0, kSr).bpm == 0.0 && detectBpm(tiny.data(), 1, kSr).bpm == 0.0, "0 and 1 frame -> 0, no crash");
        CHECK(detectBpm(tiny.data(), 1, 0).bpm == 0.0, "zero sample rate -> 0, no crash");
        std::vector<float> edge(static_cast<size_t>(8 * kSr) * 2, 0.0f);
        CHECK(analyze(edge).bpm == 0.0, "exactly 8 s of silence (the minimum length) -> 0, no crash");
        const auto track = makeDrumTrack(110, 30);
        const BpmResult a = analyze(track), b = analyze(track);
        CHECK(a.bpm == b.bpm && a.confidence == b.confidence && a.firstBeatSeconds == b.firstBeatSeconds, "deterministic: same input, identical result");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
