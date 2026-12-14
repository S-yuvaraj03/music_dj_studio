// The EQ / filter building blocks checked against their exact frequency
// responses.
#include "dj_filters.h"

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
constexpr double kSr = 48000.0;
char g_msg[200];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }
bool stable(const BiquadCoeffs &c) { return std::fabs(c.a2) < 1.0 && std::fabs(c.a1) < 1.0 + c.a2; }

/// Linkwitz-Riley 24 dB/oct = two identical Butterworth sections in series.
std::complex<double> lr4Low(double fc, double f) { const auto r = frequencyResponse(designLowPass(fc, kButterworthQ, kSr), f, kSr); return r * r; }
std::complex<double> lr4High(double fc, double f) { const auto r = frequencyResponse(designHighPass(fc, kButterworthQ, kSr), f, kSr); return r * r; }
}  // namespace

int main() {
    std::printf("=== Butterworth / Linkwitz-Riley building blocks ===\n");
    {
        const BiquadCoeffs lp = designLowPass(1000, kButterworthQ, kSr);
        CHECK(std::fabs(magnitudeDb(lp, 1000, kSr) + 3.01) < 0.05, fmt("Butterworth low-pass is -3 dB at the corner (%.2f dB)", magnitudeDb(lp, 1000, kSr)));
        const BiquadCoeffs lr = lp;
        const double lr4Corner = 2.0 * magnitudeDb(lr, 1000, kSr);
        CHECK(std::fabs(lr4Corner + 6.02) < 0.1, fmt("two in series (LR4) are -6 dB at the corner (%.2f dB)", lr4Corner));
        const double slope = 2.0 * (magnitudeDb(lr, 4000, kSr) - magnitudeDb(lr, 2000, kSr));
        CHECK(slope < -22 && slope > -26, fmt("LR4 falls 24 dB per octave (%.1f dB between 2 and 4 kHz)", slope));
    }
    {
        double worst = 0;
        for (double fc : {250.0, 2500.0}) {
            for (double f = 20; f < 20000; f *= 1.05) {
                worst = std::fmax(worst, std::fabs(std::abs(lr4Low(fc, f) + lr4High(fc, f)) - 1.0));
            }
        }
        CHECK(worst < 1e-9, fmt("low + high of each crossover add up to an all-pass: gain exactly 1 at every frequency (worst error %.1e)", worst));
    }
    {
        // The whole 3-band network at unity: LP1*AP2 + HP1*(LP2 + HP2) = AP1 * AP2
        double worst = 0;
        for (double f = 20; f < 20000; f *= 1.05) {
            const auto ap2 = lr4Low(2500, f) + lr4High(2500, f);
            const auto sum = lr4Low(250, f) * ap2 + lr4High(250, f) * lr4Low(2500, f) + lr4High(250, f) * lr4High(2500, f);
            worst = std::fmax(worst, std::fabs(std::abs(sum) - 1.0));
        }
        CHECK(worst < 1e-9, fmt("the full low/mid/high network at unity is flat (worst error %.1e)", worst));
    }
    {
        // What a kill leaves behind: gain of the remaining paths.
        auto total = [](double f, double gL, double gM, double gH) {
            const auto ap2 = lr4Low(2500, f) + lr4High(2500, f);
            return std::abs(gL * lr4Low(250, f) * ap2 + gM * lr4High(250, f) * lr4Low(2500, f) + gH * lr4High(250, f) * lr4High(2500, f));
        };
        auto db = [](double a) { return 20.0 * std::log10(a); };
        CHECK(db(total(60, 0, 1, 1)) < -40 && std::fabs(db(total(1000, 0, 1, 1))) < 0.2 && std::fabs(db(total(10000, 0, 1, 1))) < 0.2,
              fmt("kill LOW: %.0f dB at 60 Hz, 1 kHz and 10 kHz untouched (%.2f dB)", db(total(60, 0, 1, 1)), db(total(1000, 0, 1, 1))));
        CHECK(db(total(800, 1, 0, 1)) < -25 && std::fabs(db(total(60, 1, 0, 1))) < 0.5 && std::fabs(db(total(10000, 1, 0, 1))) < 0.5,
              fmt("kill MID: %.0f dB at 800 Hz, bass (%.2f dB) and treble (%.2f dB) untouched", db(total(800, 1, 0, 1)), db(total(60, 1, 0, 1)), db(total(10000, 1, 0, 1))));
        CHECK(db(total(10000, 1, 1, 0)) < -40 && std::fabs(db(total(1000, 1, 1, 0))) < 0.6 && std::fabs(db(total(60, 1, 1, 0))) < 0.1,
              fmt("kill HIGH: %.0f dB at 10 kHz, 1 kHz within %.2f dB, bass untouched", db(total(10000, 1, 1, 0)), db(total(1000, 1, 1, 0))));
        CHECK(std::fabs(db(total(60, 2, 1, 1)) - 6.0) < 0.8 && std::fabs(db(total(800, 1, 2, 1)) - 6.0) < 1.5 && std::fabs(db(total(10000, 1, 1, 2)) - 6.0) < 0.5,
              fmt("+6 dB on a band raises that band by about 6 dB (low %.1f, mid %.1f, high %.1f)", db(total(60, 2, 1, 1)), db(total(800, 1, 2, 1)), db(total(10000, 1, 1, 2))));
    }

    std::printf("\n=== the sweep filter: 12 dB/octave, 0 dB at the corner for Q = 1 ===\n");
    {
        const BiquadCoeffs lp = designLowPass(1000, 1.0, kSr);
        CHECK(std::fabs(magnitudeDb(lp, 1000, kSr)) < 0.1 && std::fabs(magnitudeDb(lp, 100, kSr)) < 0.2, "low-pass 1 kHz: unity at the corner and below");
        CHECK(magnitudeDb(lp, 4000, kSr) < -20 && magnitudeDb(lp, 4000, kSr) > -28, fmt("...-12 dB/octave above it (%.1f dB at 4 kHz)", magnitudeDb(lp, 4000, kSr)));
        const BiquadCoeffs hp = designHighPass(1000, 1.0, kSr);
        CHECK(std::fabs(magnitudeDb(hp, 1000, kSr)) < 0.1 && std::fabs(magnitudeDb(hp, 10000, kSr)) < 0.2, "high-pass 1 kHz: unity at the corner and above");
        CHECK(magnitudeDb(hp, 250, kSr) < -20 && magnitudeDb(hp, 250, kSr) > -28, fmt("...-12 dB/octave below it (%.1f dB at 250 Hz)", magnitudeDb(hp, 250, kSr)));
    }

    std::printf("\n=== stable at every setting the engine uses ===\n");
    {
        bool ok = true;
        for (double fc : {20.0, 22.5, 80.0, 250.0, 2418.0, 2500.0, 8000.0, 18400.0, 20000.0}) {
            ok = ok && stable(designLowPass(fc, kButterworthQ, kSr)) && stable(designHighPass(fc, kButterworthQ, kSr)) &&
                 stable(designLowPass(fc, 1.0, kSr)) && stable(designHighPass(fc, 1.0, kSr));
        }
        CHECK(ok, "every design has its poles inside the unit circle");
    }

    std::printf("\n=== the real-time biquad ===\n");
    {
        const BiquadCoeffs c = designLowPass(1000, 1.0, kSr);
        Biquad bq;
        bq.setCoeffs(c);
        double sumSq = 0;
        int count = 0;
        for (int n = 0; n < 48000; ++n) {
            const float y = bq.process(0, static_cast<float>(std::sin(2.0 * M_PI * 4000.0 * n / kSr)));
            if (n > 4800) { sumSq += static_cast<double>(y) * y; ++count; }
        }
        // RMS, not the sampled peak: at 12 samples per cycle the peak of the samples reads ~0.3 dB low.
        const double measuredDb = 20.0 * std::log10(std::sqrt(2.0 * sumSq / count));
        CHECK(std::fabs(measuredDb - magnitudeDb(c, 4000, kSr)) < 0.1, fmt("a 4 kHz tone through the low-pass: %.2f dB measured vs %.2f dB predicted", measuredDb, magnitudeDb(c, 4000, kSr)));
        Biquad stereo;
        stereo.setCoeffs(c);
        stereo.process(0, 1.0f);
        CHECK(stereo.process(1, 0.0f) == 0.0f, "the two channels do not leak into each other");
    }
    {
        // Priming: switching a low-pass on in the middle of a loud signal must not glitch.
        const BiquadCoeffs c = designLowPass(18400, 1.0, kSr);
        Biquad cold, primed;
        cold.setCoeffs(c); primed.setCoeffs(c);
        // start at a waveform PEAK (25.25 cycles in) - at a zero crossing there is nothing to glitch
        const double x0 = 0.5 * std::sin(2.0 * M_PI * 100.0 * 12120 / kSr);
        primed.primeDc(0, x0);
        double coldMax = 0, primedMax = 0;
        for (int n = 12120; n < 12160; ++n) {
            const float x = static_cast<float>(0.5 * std::sin(2.0 * M_PI * 100.0 * n / kSr));
            coldMax = std::fmax(coldMax, std::fabs(cold.process(0, x) - x));
            primedMax = std::fmax(primedMax, std::fabs(primed.process(0, x) - x));
        }
        CHECK(primedMax < 0.01 && coldMax > 5 * primedMax, fmt("switching a filter on mid-signal: glitch %.4f when primed vs %.3f from cold", primedMax, coldMax));
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
