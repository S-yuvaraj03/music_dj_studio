#include "sfx_synth.h"

#include <algorithm>
#include <cmath>
#include <cstdint>

namespace sfx {
namespace {

constexpr double kPi = 3.14159265358979323846;
constexpr double kTargetPeak = 0.8;

/// Deterministic white noise (same sequence every run).
struct Noise {
    uint32_t state;
    explicit Noise(uint32_t seed) : state(seed) {}
    double next() {
        state = state * 1664525u + 1013904223u;
        return static_cast<double>((state >> 8) & 0xFFFF) / 32768.0 - 1.0;
    }
};

/// Chamberlin state-variable filter. Its cutoff can change every sample,
/// which is what the sweeping sounds need. Stable below ~7 kHz at 48 kHz.
struct Svf {
    double low = 0.0;
    double band = 0.0;

    /// Returns the band-pass output (or the low-pass if [lowPass]).
    double process(double x, double cutoffHz, double q, int sampleRate, bool lowPass) {
        const double f = 2.0 * std::sin(kPi * std::min(cutoffHz, 7000.0) / sampleRate);
        low += f * band;
        const double high = x - low - band / q;
        band += f * high;
        return lowPass ? low : band;
    }
};

double smoothstep01(double x) {
    const double c = std::clamp(x, 0.0, 1.0);
    return c * c * (3.0 - 2.0 * c);
}

/// Gate with attack and release ramps: 0 outside [start, start+len].
double blast(double t, double start, double len, double attack, double release) {
    if (t < start || t > start + len) return 0.0;
    const double a = smoothstep01((t - start) / attack);
    const double r = smoothstep01((start + len - t) / release);
    return a * r;
}

/// Short fade-in, longer fade-out, normalize to the target peak, duplicate
/// to stereo. The first and last samples come out exactly 0.
std::vector<float> finish(std::vector<double> mono, int sampleRate) {
    const size_t n = mono.size();
    const size_t fadeIn = static_cast<size_t>(sampleRate) * 2 / 1000;
    const size_t fadeOut = static_cast<size_t>(sampleRate) * 12 / 1000;
    for (size_t i = 0; i < fadeIn && i < n; ++i) {
        mono[i] *= static_cast<double>(i) / static_cast<double>(fadeIn);
    }
    for (size_t i = 0; i < fadeOut && i < n; ++i) {
        mono[n - 1 - i] *= static_cast<double>(i) / static_cast<double>(fadeOut);
    }
    double peak = 0.0;
    for (double v : mono) peak = std::max(peak, std::fabs(v));
    const double scale = peak > 1e-12 ? kTargetPeak / peak : 0.0;
    std::vector<float> stereo(n * 2);
    for (size_t i = 0; i < n; ++i) {
        const auto v = static_cast<float>(mono[i] * scale);
        stereo[2 * i] = v;
        stereo[2 * i + 1] = v;
    }
    return stereo;
}

/// Air horn: three stacked, buzzy tones in the ratio 4:5:6 (a major chord -
/// the classic blare), slight vibrato, driven into soft clipping.
class HornVoice {
public:
    double next(double t, int sampleRate) {
        const double vibrato = 1.0 + 0.004 * std::sin(2.0 * kPi * 5.5 * t);
        static constexpr double ratios[3] = {4.0, 5.0, 6.0};
        static constexpr double detune[3] = {1.000, 1.003, 0.997};
        double sum = 0.0;
        for (int v = 0; v < 3; ++v) {
            phase_[v] += 2.0 * kPi * 110.0 * ratios[v] * detune[v] * vibrato / sampleRate;
            // saw-like: first 6 harmonics at 1/k
            for (int k = 1; k <= 6; ++k) sum += std::sin(k * phase_[v]) / k;
        }
        return std::tanh(0.9 * sum);
    }

private:
    double phase_[3] = {0.0, 0.0, 0.0};
};

std::vector<float> airhorn(int sr) {
    const size_t n = static_cast<size_t>(0.95 * sr);
    std::vector<double> out(n);
    HornVoice horn;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        out[i] = horn.next(t, sr) * blast(t, 0.0, 0.92, 0.025, 0.15);
    }
    return finish(std::move(out), sr);
}

std::vector<float> airhornTriple(int sr) {
    const size_t n = static_cast<size_t>(1.25 * sr);
    std::vector<double> out(n);
    HornVoice horn;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        const double gate = blast(t, 0.00, 0.16, 0.008, 0.030) +
                            blast(t, 0.22, 0.16, 0.008, 0.030) +
                            blast(t, 0.44, 0.74, 0.008, 0.120);
        out[i] = horn.next(t, sr) * gate;
    }
    return finish(std::move(out), sr);
}

/// Wailing siren: pitch follows a triangle wave between 550 and 1150 Hz.
std::vector<float> siren(int sr) {
    const double duration = 3.0;
    const size_t n = static_cast<size_t>(duration * sr);
    std::vector<double> out(n);
    double phase = 0.0;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        const double x = t * 0.8;
        const double tri = 2.0 * std::fabs(2.0 * (x - std::floor(x + 0.5))) - 1.0;
        const double freq = 850.0 + 300.0 * tri;
        phase += 2.0 * kPi * freq / sr;
        const double tone = std::sin(phase) + 0.25 * std::sin(3.0 * phase);
        out[i] = tone * blast(t, 0.0, duration, 0.03, 0.35);
    }
    return finish(std::move(out), sr);
}

/// "Pew": a very fast downward sweep from ~5 kHz.
std::vector<float> laser(int sr) {
    const size_t n = static_cast<size_t>(0.4 * sr);
    std::vector<double> out(n);
    double phase = 0.0;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        const double freq = 200.0 + 4800.0 * std::exp(-t / 0.05);
        phase += 2.0 * kPi * freq / sr;
        out[i] = (std::sin(phase) + 0.3 * std::sin(3.0 * phase)) * std::exp(-t / 0.12);
    }
    return finish(std::move(out), sr);
}

/// Build-up before a drop: filtered noise sweeping up plus a rising tone,
/// getting steadily louder, ending at its peak.
std::vector<float> riser(int sr) {
    const double duration = 3.5;
    const size_t n = static_cast<size_t>(duration * sr);
    std::vector<double> out(n);
    Noise noise(0xB0A7u);
    Svf filter;
    double phase = 0.0;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        const double progress = t / duration;
        const double amp = progress * progress;
        const double cutoff = 200.0 * std::pow(30.0, progress);
        const double hiss = filter.process(noise.next(), cutoff, 4.0, sr, false) * 0.25;
        phase += 2.0 * kPi * 80.0 * std::pow(8.0, progress) / sr;
        const double tone = 0.6 * (std::sin(phase) + 0.5 * std::sin(2.0 * phase) + 0.33 * std::sin(3.0 * phase));
        out[i] = (hiss + tone) * amp;
    }
    return finish(std::move(out), sr);
}

/// Deep impact: a sub-bass drop plus a low thump and rumble.
std::vector<float> boom(int sr) {
    const size_t n = static_cast<size_t>(2.0 * sr);
    std::vector<double> out(n);
    Noise noise(0xB00Eu);
    Svf thumpFilter, rumbleFilter;
    double phase = 0.0;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        phase += 2.0 * kPi * (38.0 + 90.0 * std::exp(-t / 0.08)) / sr;
        const double sub = std::sin(phase) * std::exp(-t / 0.45);
        const double thump = thumpFilter.process(noise.next(), 400.0, 0.7, sr, true) * std::exp(-t / 0.04) * 0.5;
        const double rumble = rumbleFilter.process(noise.next(), 120.0, 0.7, sr, true) * std::exp(-t / 0.7) * 0.25;
        out[i] = sub + thump + rumble;
    }
    return finish(std::move(out), sr);
}

/// Downward sweep: filtered noise and a tone falling from the top.
std::vector<float> fall(int sr) {
    const double duration = 1.8;
    const size_t n = static_cast<size_t>(duration * sr);
    std::vector<double> out(n);
    Noise noise(0xFA11u);
    Svf filter;
    double phase = 0.0;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        const double progress = t / duration;
        const double env = std::exp(-t / 0.8) * (1.0 - std::exp(-t / 0.01));
        const double cutoff = 6500.0 * std::pow(150.0 / 6500.0, progress);
        const double hiss = filter.process(noise.next(), cutoff, 3.0, sr, false) * 0.3;
        phase += 2.0 * kPi * 1200.0 * std::pow(100.0 / 1200.0, progress) / sr;
        out[i] = (hiss + 0.4 * std::sin(phase)) * env;
    }
    return finish(std::move(out), sr);
}

/// Hand clap: three quick noise bursts and a short tail, band-passed.
std::vector<float> clap(int sr) {
    const size_t n = static_cast<size_t>(0.4 * sr);
    std::vector<double> out(n);
    Noise noise(0xC1A9u);
    Svf filter;
    for (size_t i = 0; i < n; ++i) {
        const double t = static_cast<double>(i) / sr;
        double env = 0.0;
        for (double burst : {0.0, 0.012, 0.024}) {
            if (t >= burst && t < burst + 0.006) env = 1.0;
        }
        if (t >= 0.036) env = std::max(env, 0.9 * std::exp(-(t - 0.036) / 0.07));
        out[i] = filter.process(noise.next(), 1400.0, 1.5, sr, false) * env;
    }
    return finish(std::move(out), sr);
}

}  // namespace

std::vector<float> synthesizePad(int pad, int sampleRate) {
    switch (pad) {
        case kAirhorn: return airhorn(sampleRate);
        case kAirhornTriple: return airhornTriple(sampleRate);
        case kSiren: return siren(sampleRate);
        case kLaser: return laser(sampleRate);
        case kRiser: return riser(sampleRate);
        case kBoom: return boom(sampleRate);
        case kFall: return fall(sampleRate);
        case kClap: return clap(sampleRate);
        default: return {};
    }
}

}  // namespace sfx
