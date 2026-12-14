#pragma once

#include <cmath>
#include <complex>

/// Second-order (biquad) low-pass / high-pass designs from the well-known
/// "Audio EQ Cookbook" (R. Bristow-Johnson), plus a small real-time biquad.
/// Pure DSP - no platform dependencies - so every design can be verified
/// against its exact frequency response in the unit tests.
struct BiquadCoeffs {
    // y[n] = b0 x[n] + b1 x[n-1] + b2 x[n-2] - a1 y[n-1] - a2 y[n-2]
    double b0 = 1.0;
    double b1 = 0.0;
    double b2 = 0.0;
    double a1 = 0.0;
    double a2 = 0.0;
};

/// Q of a maximally flat (Butterworth) second-order section. Two of them in
/// series make a Linkwitz-Riley 24 dB/octave crossover, whose low-pass and
/// high-pass add up to an all-pass: flat magnitude, no matter the frequency.
constexpr double kButterworthQ = 0.70710678118654752;

/// 12 dB/octave low-pass / high-pass; a [q] above ~0.7 adds a resonant peak.
BiquadCoeffs designLowPass(double fc, double q, double sampleRate);
BiquadCoeffs designHighPass(double fc, double q, double sampleRate);

/// Complex gain of a design at [freqHz] (for the tests and for combining
/// sections).
std::complex<double> frequencyResponse(const BiquadCoeffs &c, double freqHz, double sampleRate);

/// Gain of a design at [freqHz], in dB.
double magnitudeDb(const BiquadCoeffs &c, double freqHz, double sampleRate);

/// A real-time biquad for stereo audio (direct form II transposed, double
/// precision state - the low-frequency designs need it). Coefficients can
/// be replaced between blocks; the state carries over.
class Biquad {
public:
    void setCoeffs(const BiquadCoeffs &c) { c_ = c; }

    void reset() {
        z1_[0] = z1_[1] = 0.0;
        z2_[0] = z2_[1] = 0.0;
    }

    /// Sets the state as if [x] had been fed in forever (a constant input).
    /// Used when a filter is switched on mid-signal, so it starts with no
    /// start-up glitch instead of from silence.
    void primeDc(int channel, double x) {
        const double y = (c_.b0 + c_.b1 + c_.b2) / (1.0 + c_.a1 + c_.a2) * x;
        z2_[channel] = c_.b2 * x - c_.a2 * y;
        z1_[channel] = c_.b1 * x - c_.a1 * y + z2_[channel];
    }

    float process(int channel, float x) {
        const double in = static_cast<double>(x);
        const double out = c_.b0 * in + z1_[channel];
        z1_[channel] = c_.b1 * in - c_.a1 * out + z2_[channel];
        z2_[channel] = c_.b2 * in - c_.a2 * out;
        // Flush denormals: a decaying filter tail must not slow the CPU down.
        if (std::fabs(z1_[channel]) < 1e-18) z1_[channel] = 0.0;
        if (std::fabs(z2_[channel]) < 1e-18) z2_[channel] = 0.0;
        return static_cast<float>(out);
    }

private:
    BiquadCoeffs c_;
    double z1_[2] = {0.0, 0.0};
    double z2_[2] = {0.0, 0.0};
};
