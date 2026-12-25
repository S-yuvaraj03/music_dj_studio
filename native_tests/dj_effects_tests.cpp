// The deck send effects: echo, reverb, flanger.
#include "dj_effects.h"

#include <algorithm>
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
constexpr int kSr = DeckEffect::kSampleRate;
char g_msg[260];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }

/// Runs [x] (interleaved stereo) through the effect in blocks of [block] frames.
std::vector<float> run(DeckEffect &fx, std::vector<float> x, int block = 256) {
    const size_t frames = x.size() / 2;
    for (size_t f = 0; f < frames; f += static_cast<size_t>(block)) {
        const int n = static_cast<int>(std::min<size_t>(static_cast<size_t>(block), frames - f));
        fx.process(x.data() + f * 2, n);
    }
    return x;
}

std::vector<float> zeros(double seconds) { return std::vector<float>(static_cast<size_t>(seconds * kSr) * 2, 0.0f); }

std::vector<float> noise(double seconds, float amp, unsigned seed = 7) {
    std::vector<float> x(static_cast<size_t>(seconds * kSr) * 2);
    for (auto &v : x) { seed = seed * 1664525u + 1013904223u; v = amp * (static_cast<float>((seed >> 8) & 0xFFFF) / 32768.0f - 1.0f); }
    return x;
}

std::vector<float> sine(double seconds, double hz, float amp) {
    std::vector<float> x(static_cast<size_t>(seconds * kSr) * 2);
    for (size_t i = 0; i < x.size() / 2; ++i) x[2 * i] = x[2 * i + 1] = amp * static_cast<float>(std::sin(2.0 * M_PI * hz * static_cast<double>(i) / kSr));
    return x;
}

double rms(const std::vector<float> &x, size_t fromFrame, size_t toFrame, int ch = 0) {
    double s = 0; size_t n = 0;
    for (size_t i = fromFrame; i < toFrame && 2 * i + 1 < x.size(); ++i) { const double v = x[2 * i + ch]; s += v * v; ++n; }
    return n ? std::sqrt(s / static_cast<double>(n)) : 0.0;
}

float maxAbs(const std::vector<float> &x, size_t fromFrame = 0, size_t toFrame = ~size_t(0)) {
    float m = 0;
    for (size_t i = fromFrame; i < toFrame && 2 * i + 1 < x.size(); ++i) m = std::max(m, std::max(std::fabs(x[2 * i]), std::fabs(x[2 * i + 1])));
    return m;
}

bool finite(const std::vector<float> &x) { for (float v : x) if (!std::isfinite(v)) return false; return true; }

/// Frames (left channel) where the signal has a local peak above [threshold], at least [gap] frames apart.
std::vector<size_t> peaks(const std::vector<float> &x, float threshold, size_t gap) {
    std::vector<size_t> out;
    for (size_t i = 0; i < x.size() / 2; ++i) {
        if (std::fabs(x[2 * i]) >= threshold && (out.empty() || i - out.back() > gap)) out.push_back(i);
    }
    return out;
}
}  // namespace

int main() {
    std::printf("=== off means off ===\n");
    {
        DeckEffect fx;
        CHECK(!fx.active(), "a new effect is idle");
        const auto x = noise(1.0, 0.5f);
        CHECK(run(fx, x) == x, "idle: the audio passes through bit-exact");
        fx.set(DeckEffect::kReverb, 0.5f, 0.8f, false);
        CHECK(!fx.active() && run(fx, x) == x, "settings changed but not switched on: still idle and bit-exact");
        fx.set(DeckEffect::kEcho, 0.3f, 0.0f, true);
        CHECK(run(fx, x) == x, "switched on with amount 0: the dry sound is untouched, bit for bit");
    }

    std::printf("\n=== echo ===\n");
    {
        DeckEffect fx;
        fx.set(DeckEffect::kEcho, 0.1f, 0.8f, true);
        run(fx, zeros(0.2));  // let the send settle
        auto x = zeros(2.0);
        x[0] = 1.0f;          // an impulse in the left channel
        const auto y = run(fx, x);
        const auto p = peaks(y, 0.02f, 2000);
        CHECK(p.size() >= 5 && p[0] == 0, fmt("the dry impulse is still there, followed by %.0f echoes", p.size() - 1.0));
        bool spaced = p.size() >= 4;
        for (size_t i = 1; i < p.size() && i < 6; ++i) if (std::llabs(static_cast<long long>(p[i]) - static_cast<long long>(i) * 4800) > 3) spaced = false;
        CHECK(spaced, fmt("echoes arrive every 0.1 s = 4800 frames (found at %.0f, %.0f, %.0f)", p.size() > 1 ? p[1] : 0.0, p.size() > 2 ? p[2] : 0.0, p.size() > 3 ? p[3] : 0.0));
        bool decaying = true;
        for (size_t i = 2; i < p.size() && i < 8; ++i) if (std::fabs(y[2 * p[i]]) >= std::fabs(y[2 * p[i - 1]])) decaying = false;
        CHECK(decaying && std::fabs(y[2 * p[1]]) > 0.5f && std::fabs(y[2 * p[1]]) < 1.0f, fmt("each echo is quieter than the one before (first echo %.2f of the impulse)", std::fabs(y[2 * p[1]])));
        CHECK(std::fabs(y[1]) < 1e-6f && maxAbs(y, 4000, 4700) < 1e-6f, "nothing leaks into the right channel, and nothing sounds between the echoes");
    }
    {   // the time follows the parameter
        DeckEffect fx;
        fx.set(DeckEffect::kEcho, 0.5f, 0.8f, true);
        run(fx, zeros(0.2));
        auto x = zeros(1.5); x[0] = 1.0f;
        const auto p = peaks(run(fx, x), 0.02f, 2000);
        CHECK(p.size() >= 2 && std::llabs(static_cast<long long>(p[1]) - 24000) <= 3, fmt("a delay of 0.5 s puts the first echo at frame %.0f (24000)", p.size() > 1 ? p[1] : 0.0));
    }
    {   // switching off lets the tail ring out, then everything goes idle
        DeckEffect fx;
        fx.set(DeckEffect::kEcho, 0.1f, 0.8f, true);
        run(fx, zeros(0.2));
        auto x = zeros(3.0); x[0] = 1.0f;
        fx.process(x.data(), 1);                       // the impulse goes in...
        fx.set(DeckEffect::kEcho, 0.1f, 0.8f, false);  // ...and the effect is switched off at once
        std::vector<float> rest(x.begin() + 2, x.end());
        const auto y = run(fx, rest);
        const auto p = peaks(y, 0.02f, 2000);
        CHECK(p.size() >= 3, fmt("switched off right after a hit, %.0f echoes still ring out (the tail is not cut)", static_cast<double>(p.size())));
        CHECK(fx.active(), "...the effect stays active while the tail is there");
        auto more = run(fx, zeros(10.0));
        CHECK(!fx.active() && maxAbs(run(fx, zeros(0.5))) == 0.0f, "after the tail has died away the effect is idle again");
        (void)more;
    }
    {   // changing the time while it rings: no clicks
        DeckEffect fx;
        fx.set(DeckEffect::kEcho, 0.1f, 0.8f, true);
        auto x = sine(0.5, 220.0, 0.5f);
        auto y1 = run(fx, x);
        fx.set(DeckEffect::kEcho, 0.25f, 0.8f, true);
        auto y2 = run(fx, sine(1.5, 220.0, 0.5f));
        y1.insert(y1.end(), y2.begin(), y2.end());
        float worst = 0;
        for (size_t i = 1; i < y1.size() / 2; ++i) worst = std::max(worst, std::fabs(y1[2 * i] - y1[2 * (i - 1)]));
        CHECK(worst < 0.15f, fmt("moving the echo time from 0.10 s to 0.25 s while it plays glides: biggest sample-to-sample step %.3f (a click would be 0.5+)", worst));
    }

    std::printf("\n=== reverb ===\n");
    {
        auto impulse = [](double seconds) { auto x = zeros(seconds); x[0] = 1.0f; x[1] = 1.0f; return x; };
        auto lateEnergy = [&](float size) {
            DeckEffect fx;
            fx.set(DeckEffect::kReverb, size, 1.0f, true);
            run(fx, zeros(0.2));
            const auto y = run(fx, impulse(4.0));
            return std::make_pair(rms(y, 1 * kSr, 2 * kSr), rms(y, 100, kSr / 2));
        };
        const auto small = lateEnergy(0.1f), large = lateEnergy(0.95f);
        const double ratioDb = 20.0 * std::log10(large.first / small.first);
        CHECK(small.second > 0.001 && large.second > 0.001, "an impulse produces a reverb tail (not silence)");
        CHECK(ratioDb > 6.0, fmt("a large room rings longer than a small one: 1-2 s after the hit it is %.1f dB louder", ratioDb));
        DeckEffect fx;
        fx.set(DeckEffect::kReverb, 0.6f, 1.0f, true);
        run(fx, zeros(0.2));
        const auto y = run(fx, impulse(6.0));
        const double early = rms(y, 0, kSr), late = rms(y, 4 * kSr, 6 * kSr);
        CHECK(late < early * 0.2 && finite(y), fmt("the tail decays: %.4f in the first second, %.5f at 4-6 s", early, late));
        double corr = 0, el = 0, er = 0;
        for (size_t i = 2000; i < 30000; ++i) { corr += y[2 * i] * y[2 * i + 1]; el += y[2 * i] * y[2 * i]; er += y[2 * i + 1] * y[2 * i + 1]; }
        CHECK(std::fabs(corr / std::sqrt(el * er)) < 0.5, fmt("left and right differ (correlation %.2f): a wide reverb, not a mono one", corr / std::sqrt(el * er)));
        for (float size : {0.0f, 0.5f, 1.0f}) {
            DeckEffect f2;
            f2.set(DeckEffect::kReverb, size, 1.0f, true);
            const auto n = noise(8.0, 0.5f);
            const auto out = run(f2, n);
            double dryRms = rms(n, 2 * kSr, 8 * kSr), wet = 0;
            { double s = 0; size_t c = 0; for (size_t i = 2 * kSr; i < 8 * static_cast<size_t>(kSr); ++i) { const double d = out[2 * i] - n[2 * i]; s += d * d; ++c; } wet = std::sqrt(s / static_cast<double>(c)); }
            CHECK(wet / dryRms > 0.15 && wet / dryRms < 1.5 && finite(out) && maxAbs(out) < 3.0f, fmt("room size %.1f on noise: the reverb is %.2f x the dry level (a sensible mix), nothing blows up", size, wet / dryRms));
        }
    }

    std::printf("\n=== flanger ===\n");
    {
        DeckEffect fx;
        fx.set(DeckEffect::kFlanger, 2.0f, 1.0f, true);
        run(fx, zeros(0.1));
        const auto y = run(fx, sine(4.0, 1000.0, 0.5f));
        double lo = 1e9, hi = 0;
        for (size_t w = static_cast<size_t>(0.5 * kSr); w + 960 < static_cast<size_t>(3.5 * kSr); w += 480) { const double r = rms(y, w, w + 960); lo = std::min(lo, r); hi = std::max(hi, r); }
        CHECK(hi / lo > 3.0 && finite(y), fmt("a steady 1 kHz tone swells and nulls as the comb sweeps past it: loudest/quietest = %.1f", hi / lo));
        DeckEffect plain;
        plain.set(DeckEffect::kFlanger, 2.0f, 0.0f, true);
        const auto x = sine(1.0, 1000.0, 0.5f);
        CHECK(run(plain, x) == x, "amount 0: the dry sound is untouched");
        DeckEffect loud;
        loud.set(DeckEffect::kFlanger, 0.5f, 1.0f, true);
        CHECK(maxAbs(run(loud, noise(20.0, 0.9f))) < 4.0f, "20 s of loud noise through the fastest flanger stays bounded");
    }

    std::printf("\n=== changing the effect while it plays ===\n");
    {   // ONE continuous sine, so any step in the output comes from the effect itself
        DeckEffect fx;
        auto input = sine(2.4, 330.0, 0.4f);
        const int types[4] = {DeckEffect::kEcho, DeckEffect::kReverb, DeckEffect::kFlanger, DeckEffect::kEcho};
        const float params[4] = {0.2f, 0.6f, 1.0f, 0.15f};
        std::vector<float> all;
        const size_t part = static_cast<size_t>(0.6 * kSr);
        for (size_t step = 0; step < 4; ++step) {
            fx.set(types[step], params[step], 0.7f, true);
            const std::vector<float> slice(input.begin() + static_cast<long>(step * part * 2), input.begin() + static_cast<long>((step + 1) * part * 2));
            const auto out = run(fx, slice);
            all.insert(all.end(), out.begin(), out.end());
        }
        float worst = 0;
        for (size_t i = 1; i < all.size() / 2; ++i) worst = std::max(worst, std::fabs(all[2 * i] - all[2 * (i - 1)]));
        CHECK(worst < 0.1f && finite(all), fmt("echo -> reverb -> flanger -> echo mid-sound: biggest step %.3f (the dry sine alone: 0.017) - no pops, not even when the new echo first sounds", worst));
    }

    std::printf("\n=== bad input and housekeeping ===\n");
    {
        DeckEffect fx;
        fx.set(DeckEffect::kEcho, 0.1f, 0.5f, true);
        fx.set(99, std::nanf(""), std::nanf(""), true);
        fx.set(-3, 1.0f / 0.0f, 5.0f, true);
        const auto y = run(fx, noise(1.0, 0.5f));
        CHECK(finite(y) && maxAbs(y) < 3.0f && fx.active(), "an unknown type, NaN and infinite values are ignored, an amount above 1 is capped: still working, still finite");
        fx.stop();
        CHECK(!fx.active() && maxAbs(run(fx, zeros(0.5))) == 0.0f, "stop(): silent at once, no tail");
        DeckEffect a, b;
        a.set(DeckEffect::kReverb, 0.5f, 0.6f, true); b.set(DeckEffect::kReverb, 0.5f, 0.6f, true);
        const auto n = noise(2.0, 0.6f);
        CHECK(run(a, n) == run(b, n), "deterministic: two effects given the same sound give identical results");
        DeckEffect c, d;
        c.set(DeckEffect::kEcho, 0.12f, 0.7f, true); d.set(DeckEffect::kEcho, 0.12f, 0.7f, true);
        const auto m = noise(3.0, 0.6f);
        CHECK(run(c, m, 64) == run(d, m, 1024), "...and the block size makes no difference to the result");
    }

    std::printf("\n=== speed ===\n");
    {
        DeckEffect fx;
        fx.set(DeckEffect::kReverb, 0.9f, 1.0f, true);
        const auto x = noise(60.0, 0.5f);
        const auto t0 = std::chrono::steady_clock::now();
        run(fx, x);
        const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        std::printf("      (60 s of stereo through the reverb: %.0f ms with the sanitizers on)\n", ms);
        CHECK(ms < 20000, "the reverb, the heaviest effect, runs far faster than real time even with the sanitizers on");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
