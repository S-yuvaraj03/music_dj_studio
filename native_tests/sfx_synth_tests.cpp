// Tests for the synthesized sound effects: every pad is checked for
// well-formedness AND for the character it is supposed to have (the laser
// sweeps down, the riser builds, the triple horn has three blasts...).
#include "sfx_synth.h"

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

std::vector<float> left(const std::vector<float> &st) {
    std::vector<float> m(st.size() / 2);
    for (size_t i = 0; i < m.size(); ++i) m[i] = st[2 * i];
    return m;
}

double rms(const std::vector<float> &m, double fromSec, double toSec) {
    const size_t a = static_cast<size_t>(fromSec * kSr);
    const size_t b = std::min(m.size(), static_cast<size_t>(toSec * kSr));
    if (b <= a) return 0.0;
    double s = 0;
    for (size_t i = a; i < b; ++i) s += static_cast<double>(m[i]) * m[i];
    return std::sqrt(s / static_cast<double>(b - a));
}

/// Zero crossings per second inside a window - a robust "how bright / how high" measure.
double zeroCrossRate(const std::vector<float> &m, double fromSec, double lenSec) {
    const size_t a = static_cast<size_t>(fromSec * kSr);
    const size_t b = std::min(m.size(), a + static_cast<size_t>(lenSec * kSr));
    int crossings = 0;
    for (size_t i = a + 1; i < b; ++i)
        if ((m[i - 1] < 0) != (m[i] < 0)) ++crossings;
    return crossings / lenSec;
}

double goertzel(const std::vector<float> &m, size_t start, size_t len, double freq) {
    const double w = 2.0 * M_PI * freq / kSr;
    const double c = 2.0 * std::cos(w);
    double s1 = 0, s2 = 0;
    for (size_t i = 0; i < len && start + i < m.size(); ++i) {
        const double s = m[start + i] + c * s1 - s2;
        s2 = s1;
        s1 = s;
    }
    return s1 * s1 + s2 * s2 - c * s1 * s2;
}

double dominantFreq(const std::vector<float> &m, double atSec, double lo, double hi, double step) {
    const auto start = static_cast<size_t>(atSec * kSr);
    double best = lo, bestMag = -1;
    for (double f = lo; f <= hi; f += step) {
        const double mag = goertzel(m, start, 2048, f);
        if (mag > bestMag) { bestMag = mag; best = f; }
    }
    return best;
}

/// Number of separate loud bursts (RMS in 10 ms windows crossing 25% of the loudest).
int countBursts(const std::vector<float> &m) {
    std::vector<double> env;
    for (double t = 0; t + 0.01 <= m.size() / static_cast<double>(kSr); t += 0.01) env.push_back(rms(m, t, t + 0.01));
    const double top = *std::max_element(env.begin(), env.end());
    int bursts = 0;
    bool inside = false;
    for (double e : env) {
        if (!inside && e > 0.25 * top) { inside = true; ++bursts; }
        else if (inside && e < 0.10 * top) inside = false;
    }
    return bursts;
}

char g_msg[200];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }
}  // namespace

int main() {
    const char *names[] = {"airhorn", "airhorn x3", "siren", "laser", "riser", "boom", "fall", "clap"};

    std::printf("=== every pad: well-formed ===\n");
    std::vector<std::vector<float>> pads;
    for (int p = 0; p < sfx::kPadCount; ++p) pads.push_back(sfx::synthesizePad(p, kSr));
    for (int p = 0; p < sfx::kPadCount; ++p) {
        const auto &st = pads[p];
        const double seconds = st.size() / 2.0 / kSr;
        float peak = 0; bool finite = true;
        for (float v : st) { peak = std::max(peak, std::fabs(v)); if (!std::isfinite(v)) finite = false; }
        char msg[160];
        std::snprintf(msg, sizeof msg, "%s: %.2f s, peak %.3f, all finite, starts and ends at exactly 0", names[p], seconds, peak);
        CHECK(finite && seconds > 0.2 && seconds < 4.0 && peak > 0.79f && peak < 0.81f &&
              st[0] == 0.0f && st[1] == 0.0f && st[st.size() - 2] == 0.0f && st[st.size() - 1] == 0.0f, msg);
        CHECK(sfx::synthesizePad(p, kSr) == st, fmt("  deterministic: a second render is bit-identical"));
        CHECK(rms(left(st), 0, seconds) > 0.03, fmt("  audible: RMS is well above silence"));
    }
    CHECK(sfx::synthesizePad(-1, kSr).empty() && sfx::synthesizePad(99, kSr).empty(), "unknown pad index -> empty (no crash)");

    std::printf("\n=== character ===\n");
    {
        const auto m = left(pads[sfx::kAirhorn]);
        const double f = dominantFreq(m, 0.3, 150, 2000, 5);
        CHECK(f > 300 && f < 1500 && countBursts(m) == 1, fmt("airhorn: one sustained blast, loudest tone %.0f Hz", f));
        const auto m3 = left(pads[sfx::kAirhornTriple]);
        CHECK(countBursts(m3) == 3, fmt("airhorn x3: exactly three blasts (found %.0f)", countBursts(m3)));
    }
    {
        const auto m = left(pads[sfx::kSiren]);
        double lo = 1e9, hi = 0;
        for (double t = 0.2; t < 2.5; t += 0.2) {
            const double f = dominantFreq(m, t, 400, 1600, 10);
            lo = std::min(lo, f); hi = std::max(hi, f);
        }
        CHECK(lo > 450 && hi < 1350 && hi - lo > 300, fmt("siren: pitch wails between %.0f and %.0f Hz", lo, hi));
    }
    {
        const auto m = left(pads[sfx::kLaser]);
        const double early = dominantFreq(m, 0.005, 100, 6000, 20);
        const double late = dominantFreq(m, 0.20, 100, 6000, 20);
        CHECK(early > 1500 && late < 600, fmt("laser: sweeps DOWN from %.0f Hz to %.0f Hz", early, late));
    }
    {
        const auto m = left(pads[sfx::kRiser]);
        const double dur = m.size() / static_cast<double>(kSr);
        const double growth = rms(m, dur * 0.66, dur) / std::max(1e-9, rms(m, 0, dur * 0.33));
        const double zEarly = zeroCrossRate(m, 0.3, 0.1), zLate = zeroCrossRate(m, dur - 0.4, 0.1);
        CHECK(growth > 4.0 && zLate > zEarly * 1.5, fmt("riser: gets %.1fx louder and brighter (zero-crossings %.0f -> %.0f per s)", growth, zEarly, zLate));
    }
    {
        const auto m = left(pads[sfx::kBoom]);
        const double f = dominantFreq(m, 0.10, 20, 400, 5);
        CHECK(f < 120 && rms(m, 0.0, 0.3) > 3.0 * rms(m, 1.5, 1.9), fmt("boom: deep (%.0f Hz) and dying away", f));
    }
    {
        const auto m = left(pads[sfx::kFall]);
        const double dur = m.size() / static_cast<double>(kSr);
        const double zEarly = zeroCrossRate(m, 0.1, 0.1), zLate = zeroCrossRate(m, dur * 0.6, 0.1);
        CHECK(zEarly > 1.8 * zLate && rms(m, 0.05, 0.25) > 2.5 * rms(m, dur - 0.4, dur - 0.1), fmt("fall: sweeps down (zero-crossings %.0f -> %.0f per s) and fades", zEarly, zLate));
    }
    {
        const auto m = left(pads[sfx::kClap]);
        CHECK(rms(m, 0.0, 0.04) > 3.0 * rms(m, 0.25, 0.29), "clap: sharp burst at the start, short tail");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
