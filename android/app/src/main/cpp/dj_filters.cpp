#include "dj_filters.h"

namespace {

constexpr double kPi = 3.14159265358979323846;

BiquadCoeffs normalized(double b0, double b1, double b2, double a0, double a1, double a2) {
    BiquadCoeffs c;
    c.b0 = b0 / a0;
    c.b1 = b1 / a0;
    c.b2 = b2 / a0;
    c.a1 = a1 / a0;
    c.a2 = a2 / a0;
    return c;
}

}  // namespace

BiquadCoeffs designLowPass(double fc, double q, double sampleRate) {
    const double w0 = 2.0 * kPi * fc / sampleRate;
    const double cosw = std::cos(w0);
    const double alpha = std::sin(w0) / (2.0 * q);
    return normalized(
            (1.0 - cosw) / 2.0, 1.0 - cosw, (1.0 - cosw) / 2.0,
            1.0 + alpha, -2.0 * cosw, 1.0 - alpha);
}

BiquadCoeffs designHighPass(double fc, double q, double sampleRate) {
    const double w0 = 2.0 * kPi * fc / sampleRate;
    const double cosw = std::cos(w0);
    const double alpha = std::sin(w0) / (2.0 * q);
    return normalized(
            (1.0 + cosw) / 2.0, -(1.0 + cosw), (1.0 + cosw) / 2.0,
            1.0 + alpha, -2.0 * cosw, 1.0 - alpha);
}

std::complex<double> frequencyResponse(const BiquadCoeffs &c, double freqHz, double sampleRate) {
    const double w = 2.0 * kPi * freqHz / sampleRate;
    const std::complex<double> z1 = std::polar(1.0, -w);
    const std::complex<double> z2 = std::polar(1.0, -2.0 * w);
    return (c.b0 + c.b1 * z1 + c.b2 * z2) / (1.0 + c.a1 * z1 + c.a2 * z2);
}

double magnitudeDb(const BiquadCoeffs &c, double freqHz, double sampleRate) {
    return 20.0 * std::log10(std::abs(frequencyResponse(c, freqHz, sampleRate)));
}
