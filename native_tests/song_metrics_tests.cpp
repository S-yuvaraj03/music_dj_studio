// Loudness (ITU-R BS.1770 / EBU R128) and silence detection.
#include "song_metrics.h"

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
constexpr int kSr = metrics::kSampleRate;
char g_msg[240];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }

double dbToLinear(double db) { return std::pow(10.0, db / 20.0); }

/// Stereo sine; [right] 0 leaves the right channel silent.
std::vector<float> sine(double seconds, double hz, double peakDb, bool right = true) {
    const auto frames = static_cast<size_t>(seconds * kSr);
    std::vector<float> st(frames * 2);
    const double amp = dbToLinear(peakDb);
    for (size_t i = 0; i < frames; ++i) {
        const auto v = static_cast<float>(amp * std::sin(2.0 * M_PI * hz * static_cast<double>(i) / kSr));
        st[2 * i] = v;
        st[2 * i + 1] = right ? v : 0.0f;
    }
    return st;
}

std::vector<float> join(std::initializer_list<std::vector<float>> parts) {
    std::vector<float> all;
    for (const auto &p : parts) all.insert(all.end(), p.begin(), p.end());
    return all;
}

std::vector<float> silence(double seconds) { return std::vector<float>(static_cast<size_t>(seconds * kSr) * 2, 0.0f); }

double lufs(const std::vector<float> &st) {
    const metrics::Loudness l = metrics::measureLoudness(st.data(), st.size() / 2);
    return l.valid ? l.integratedLufs : -999.0;
}
}  // namespace

int main() {
    std::printf("=== loudness: the published reference ===\n");
    {
        const double ref = lufs(sine(20, 1000, -23.0));
        CHECK(std::fabs(ref + 23.0) < 0.1, fmt("EBU Tech 3341 reference: a stereo 1 kHz sine at -23 dBFS reads %.3f LUFS (-23.0 expected)", ref));
        const double loud = lufs(sine(20, 1000, -3.0));
        CHECK(std::fabs(loud + 3.0) < 0.1, fmt("...and at -3 dBFS reads %.3f LUFS", loud));
    }

    std::printf("\n=== loudness: how it behaves ===\n");
    {
        const double a = lufs(sine(15, 1000, -26.0)), b = lufs(sine(15, 1000, -20.0));
        CHECK(std::fabs((b - a) - 6.0) < 0.01, fmt("a level 6 dB higher reads 6 LU higher (difference %.4f)", b - a));
        const double both = lufs(sine(15, 1000, -20.0, true)), one = lufs(sine(15, 1000, -20.0, false));
        CHECK(std::fabs((both - one) - 3.01) < 0.02, fmt("one channel silent reads 3.01 LU lower than both (difference %.3f)", both - one));
        const double low = lufs(sine(15, 50, -20.0)), mid = lufs(sine(15, 1000, -20.0)), high = lufs(sine(15, 8000, -20.0));
        CHECK(low < mid - 1.0, fmt("K-weighting: 50 Hz counts for less than 1 kHz (%.2f vs %.2f LUFS)", low, mid));
        CHECK(high > mid + 3.0, fmt("K-weighting: 8 kHz counts for more than 1 kHz (%.2f vs %.2f LUFS)", high, mid));
        const auto one20 = sine(20, 1000, -20.0);
        CHECK(lufs(one20) == lufs(one20), "deterministic");
    }

    std::printf("\n=== loudness: gating ===\n");
    {
        const double loudAlone = lufs(sine(10, 1000, -20.0));
        const double withQuiet = lufs(join({sine(10, 1000, -20.0), sine(20, 1000, -60.0)}));
        CHECK(std::fabs(withQuiet - loudAlone) < 0.3, fmt("10 s at -20 dB plus 20 s at -60 dB reads %.2f (the loud part alone: %.2f): the quiet part is gated out", withQuiet, loudAlone));
        CHECK(!metrics::measureLoudness(sine(10, 1000, -85.0).data(), 10 * kSr).valid, "audio below -70 LUFS is silence, not a loudness");
        const auto none = silence(5);
        CHECK(!metrics::measureLoudness(none.data(), 5 * kSr).valid, "digital silence is not valid");
        const auto tiny = sine(0.3, 1000, -20.0);
        CHECK(!metrics::measureLoudness(tiny.data(), tiny.size() / 2).valid, "less than 400 ms (one block) cannot be measured");
        CHECK(!metrics::measureLoudness(nullptr, 1000).valid, "null audio is refused");
    }

    std::printf("\n=== sample peak ===\n");
    {
        std::vector<float> st = sine(5, 1000, -20.0);
        st[2 * 1234 + 1] = -0.8f;
        const metrics::Loudness l = metrics::measureLoudness(st.data(), st.size() / 2);
        CHECK(std::fabs(l.samplePeak - 0.8) < 1e-6, fmt("the loudest sample counts, negative ones too (%.3f)", l.samplePeak));
    }

    std::printf("\n=== audible range (silence at the ends) ===\n");
    {
        const auto song = join({silence(2.0), sine(10, 440, -12.0), silence(3.0)});
        const metrics::AudibleRange r = metrics::findAudibleRange(song.data(), song.size() / 2, kSr);
        CHECK(r.valid && r.startSeconds > 1.9 && r.startSeconds <= 2.0 && r.endSeconds >= 12.2 && r.endSeconds < 12.4,
              fmt("2 s silence + 10 s tone + 3 s silence: audible from %.3f s to %.3f s (about 1.95 to 12.25)", r.startSeconds, r.endSeconds));
        const auto whole = sine(8, 440, -12.0);
        const metrics::AudibleRange w = metrics::findAudibleRange(whole.data(), whole.size() / 2, kSr);
        CHECK(w.valid && w.startSeconds == 0.0 && std::fabs(w.endSeconds - 8.0) < 1e-9, "a song with no silence at the ends is audible from 0 to its end");
        const auto quiet = silence(5);
        CHECK(!metrics::findAudibleRange(quiet.data(), quiet.size() / 2, kSr).valid, "an all-silent song has no audible range");
        auto click = silence(6.0);
        for (int i = 0; i < 240; ++i) click[2 * (3 * kSr + i)] = 0.5f;  // a single 5 ms click
        CHECK(!metrics::findAudibleRange(click.data(), click.size() / 2, kSr).valid, "a lone 5 ms click in the silence does not count as music");
        const auto faint = sine(5, 440, -70.0);
        CHECK(!metrics::findAudibleRange(faint.data(), faint.size() / 2, kSr).valid, "-70 dBFS is below the -50 dBFS threshold");
        auto fade = sine(4, 440, -6.0);  // 4 s tone fading linearly to nothing, then 4 s of silence
        for (size_t i = 0; i < fade.size() / 2; ++i) { const float g = 1.0f - static_cast<float>(i) / static_cast<float>(fade.size() / 2); fade[2 * i] *= g; fade[2 * i + 1] *= g; }
        const auto faded = join({fade, silence(4.0)});
        const metrics::AudibleRange f = metrics::findAudibleRange(faded.data(), faded.size() / 2, kSr);
        CHECK(f.valid && f.endSeconds > 4.1 && f.endSeconds < 4.35, fmt("a fade-out is followed down to the -50 dB threshold: ends at %.3f s (the fade ends at 4.0, plus the 0.25 s margin)", f.endSeconds));
        CHECK(!metrics::findAudibleRange(nullptr, 100, kSr).valid && !metrics::findAudibleRange(song.data(), 0, kSr).valid && !metrics::findAudibleRange(song.data(), 100, 0).valid, "null audio, no frames and a zero sample rate are refused");
    }

    std::printf("\n=== speed ===\n");
    {
        const auto fourMin = sine(240, 1000, -14.0);
        const auto t0 = std::chrono::steady_clock::now();
        metrics::measureLoudness(fourMin.data(), fourMin.size() / 2);
        metrics::findAudibleRange(fourMin.data(), fourMin.size() / 2, kSr);
        const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        std::printf("      (both measurements on a 4-minute song: %.0f ms - unoptimized, sanitizers on)\n", ms);
        CHECK(ms < 8000, "both measurements on a 4-minute song take well under 8 seconds even with the sanitizers on");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
