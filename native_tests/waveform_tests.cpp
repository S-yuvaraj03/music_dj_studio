// Tests for computeWaveform, using signals whose exact peak / rms are known.
#include "waveform.h"

#include <chrono>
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
constexpr int kBps = 50;
char g_msg[200];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }
}  // namespace

int main() {
    std::printf("=== shape ===\n");
    {
        std::vector<float> sine(static_cast<size_t>(10 * kSr) * 2);
        for (int i = 0; i < 10 * kSr; ++i) {
            // 500 Hz = exactly 10 cycles per 20 ms bucket, so every bucket has the same exact rms
            const auto v = static_cast<float>(0.5 * std::sin(2.0 * M_PI * 500.0 * i / kSr));
            sine[2 * i] = v;
            sine[2 * i + 1] = v;
        }
        const auto w = computeWaveform(sine.data(), 10 * kSr, kSr, kBps);
        CHECK(w.size() == 500 * 2, fmt("10 s at 50 buckets/s -> 500 buckets (got %.0f)", w.size() / 2.0));
        double worstPeak = 0, worstRms = 0;
        for (size_t b = 0; b < 500; ++b) {
            worstPeak = std::fmax(worstPeak, std::fabs(w[2 * b] - 0.5));
            worstRms = std::fmax(worstRms, std::fabs(w[2 * b + 1] - 0.5 / std::sqrt(2.0)));
        }
        CHECK(worstPeak < 0.0005 && worstRms < 0.0005, fmt("sine of amplitude 0.5: every bucket peaks at 0.5 (off by %.4f) and has rms 0.354 (off by %.4f)", worstPeak, worstRms));
    }
    {
        std::vector<float> silence(static_cast<size_t>(3 * kSr) * 2, 0.0f);
        const auto w = computeWaveform(silence.data(), 3 * kSr, kSr, kBps);
        bool allZero = true;
        for (float v : w) if (v != 0.0f) allZero = false;
        CHECK(!w.empty() && allZero, "silence -> all zeros");
    }
    {
        std::vector<float> clicks(static_cast<size_t>(10 * kSr) * 2, 0.0f);
        clicks[2 * (3 * kSr + 100)] = 1.0f;  // one loud sample, 3.0 s + 100 frames in
        const auto w = computeWaveform(clicks.data(), 10 * kSr, kSr, kBps);
        const size_t bucket = (3 * kSr + 100) / (kSr / kBps);  // 150
        CHECK(w[2 * bucket] == 1.0f && w[2 * (bucket - 1)] == 0.0f && w[2 * (bucket + 1)] == 0.0f,
              fmt("a single click lands in exactly one bucket (bucket %.0f)", static_cast<double>(bucket)));
        CHECK(std::fabs(w[2 * bucket + 1] - std::sqrt(1.0 / 1920.0)) < 1e-6, "...with rms sqrt(1/1920), as the maths says");
    }
    {
        std::vector<float> uneven(static_cast<size_t>(kSr) * 2);
        for (int i = 0; i < kSr; ++i) { uneven[2 * i] = 0.2f; uneven[2 * i + 1] = 0.8f; }
        const auto w = computeWaveform(uneven.data(), kSr, kSr, kBps);
        CHECK(std::fabs(w[0] - 0.8f) < 1e-6 && std::fabs(w[1] - std::sqrt((0.04 + 0.64) / 2.0)) < 1e-6,
              "left 0.2 / right 0.8: peak is the louder channel (0.8), rms covers both (0.583)");
    }

    std::printf("\n=== edges ===\n");
    {
        const size_t frames = static_cast<size_t>(10.01 * kSr);  // 480480: not a whole number of buckets
        std::vector<float> dc(frames * 2, 0.5f);
        const auto w = computeWaveform(dc.data(), frames, kSr, kBps);
        CHECK(w.size() / 2 == 501 && std::fabs(w[2 * 500 + 1] - 0.5f) < 1e-6 && std::fabs(w[2 * 500] - 0.5f) < 1e-6,
              "a track that ends mid-bucket: the short last bucket is measured over what it holds (rms 0.5, not diluted)");
    }
    {
        std::vector<float> s(2, 0.3f);
        CHECK(computeWaveform(s.data(), 1, kSr, kBps).size() == 2, "a 1-frame track -> one bucket");
        CHECK(computeWaveform(nullptr, 100, kSr, kBps).empty(), "null audio -> empty");
        CHECK(computeWaveform(s.data(), 0, kSr, kBps).empty(), "zero frames -> empty");
        CHECK(computeWaveform(s.data(), 1, 0, kBps).empty() && computeWaveform(s.data(), 1, kSr, 0).empty(), "unusable rates -> empty");
        CHECK(computeWaveform(s.data(), 1, 10, 1000).size() == 2, "more buckets per second than samples: still one frame per bucket, no divide-by-zero");
    }
    {
        std::vector<float> noise(static_cast<size_t>(5 * kSr) * 2);
        unsigned s = 1;
        for (auto &v : noise) { s = s * 1664525u + 1013904223u; v = static_cast<float>((s >> 8) & 0xFFFF) / 32768.0f - 1.0f; }
        CHECK(computeWaveform(noise.data(), 5 * kSr, kSr, kBps) == computeWaveform(noise.data(), 5 * kSr, kSr, kBps), "deterministic");
    }

    std::printf("\n=== speed ===\n");
    {
        std::vector<float> long_track(static_cast<size_t>(300) * kSr * 2, 0.25f);
        const auto t0 = std::chrono::steady_clock::now();
        const auto w = computeWaveform(long_track.data(), 300 * static_cast<size_t>(kSr), kSr, kBps);
        const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        CHECK(w.size() == 15000 * 2 && ms < 3000, fmt("5-minute track: 15000 buckets in %.0f ms (limit 3000 for sanitized builds)", ms));
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
