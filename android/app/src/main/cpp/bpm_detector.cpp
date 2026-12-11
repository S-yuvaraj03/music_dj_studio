#include "bpm_detector.h"

#include <algorithm>
#include <cmath>
#include <vector>

namespace {

constexpr double kPi = 3.14159265358979323846;

constexpr int kHop = 256;                      // onset-curve resolution (5.3 ms at 48 kHz)
constexpr double kMinBpm = 55.0;
constexpr double kMaxBpm = 215.0;
constexpr double kMinSeconds = 8.0;            // shorter tracks: no reliable estimate
constexpr double kMaxAnalysisSeconds = 150.0;  // long tracks: analyze the middle

// The reported tempo is folded into this window by octaves (x2 / x0.5), the
// usual DJ-software convention: a pulse at 150 BPM and one at 75 BPM are the
// same music, and only the octave is ambiguous.
constexpr double kWindowLowBpm = 75.0;
constexpr double kWindowHighBpm = 150.0;

constexpr double kConfidenceFullScale = 0.6;   // autocorrelation score that counts as "fully confident"
constexpr double kMinReportedConfidence = 0.30;  // below this: say "unknown" rather than guess

// Crossover frequencies for the three analysis bands.
constexpr double kLowCutHz = 150.0;
constexpr double kMidCutHz = 2500.0;

// The track is first scaled to this overall RMS, so every threshold below
// means the same thing for a quiet track and a loud one.
constexpr double kReferenceRms = 0.1;

// Band energy is measured over a window of this many hops (centered), not
// per hop: averaging over ~21 ms flattens fast amplitude beating of
// sustained tones (which would otherwise alias into fake periodicity) while
// real drum hits - which rise over many milliseconds - still come through.
constexpr size_t kEnergyWindowBlocks = 4;

// Onset activity in log-energy units: increases smaller than the gate are
// ripple, not hits; a band whose remaining activity is this weak is treated
// as silent (normalizing it would blow its tiny ripple up into fake onsets).
constexpr double kFluxGate = 0.03;
constexpr double kMinBandFluxRms = 0.05;

// Onset curve smoothing (centered box, in hops).
constexpr size_t kSmoothingHops = 3;

/// Onset strength per hop, from three bands (low / mid / high).
std::vector<double> computeOnsetEnvelope(const float *stereo, size_t frames, int32_t sampleRate) {
    const size_t blocks = frames / kHop;

    // Level normalization.
    double sumSq = 0.0;
    for (size_t i = 0; i < frames * 2; ++i) sumSq += static_cast<double>(stereo[i]) * stereo[i];
    const double overallRms = std::sqrt(sumSq / static_cast<double>(frames * 2));
    if (overallRms < 1e-5) return std::vector<double>(blocks, 0.0);  // digital silence
    const double gain = kReferenceRms / overallRms;

    const double a1 = 1.0 - std::exp(-2.0 * kPi * kLowCutHz / sampleRate);
    const double a2 = 1.0 - std::exp(-2.0 * kPi * kMidCutHz / sampleRate);
    double lp1 = 0.0;
    double lp2 = 0.0;

    std::vector<double> blockEnergy[3];
    for (auto &v : blockEnergy) v.assign(blocks, 0.0);
    for (size_t b = 0; b < blocks; ++b) {
        double e[3] = {0.0, 0.0, 0.0};
        for (int i = 0; i < kHop; ++i) {
            const size_t f = b * kHop + static_cast<size_t>(i);
            const double x = gain * 0.5 * (static_cast<double>(stereo[2 * f]) + static_cast<double>(stereo[2 * f + 1]));
            lp1 += a1 * (x - lp1);
            lp2 += a2 * (x - lp2);
            const double low = lp1;
            const double mid = lp2 - lp1;
            const double high = x - lp2;
            e[0] += low * low;
            e[1] += mid * mid;
            e[2] += high * high;
        }
        for (int k = 0; k < 3; ++k) blockEnergy[k][b] = e[k] / kHop;
    }

    // Windowed (centered) energy -> log -> per-band onset flux, gated; each
    // band normalized so no band drowns the others.
    std::vector<double> env(blocks, 0.0);
    const size_t half = kEnergyWindowBlocks / 2;
    for (int k = 0; k < 3; ++k) {
        std::vector<double> prefix(blocks + 1, 0.0);
        for (size_t b = 0; b < blocks; ++b) prefix[b + 1] = prefix[b] + blockEnergy[k][b];
        std::vector<double> logE(blocks, 0.0);
        for (size_t b = 0; b < blocks; ++b) {
            const size_t lo = b > half ? b - half : 0;
            const size_t hi = std::min(blocks, b + half + 1);
            const double windowEnergy = (prefix[hi] - prefix[lo]) / static_cast<double>(hi - lo);
            logE[b] = std::log1p(1000.0 * windowEnergy);
        }

        std::vector<double> flux(blocks, 0.0);
        double fluxSumSq = 0.0;
        for (size_t b = 1; b < blocks; ++b) {
            const double rise = logE[b] - logE[b - 1];
            flux[b] = rise > kFluxGate ? rise : 0.0;
            fluxSumSq += flux[b] * flux[b];
        }
        const double rms = std::sqrt(fluxSumSq / static_cast<double>(std::max<size_t>(blocks, 1)));
        if (rms < kMinBandFluxRms) continue;  // band is (almost) silent: contributes nothing
        for (size_t b = 0; b < blocks; ++b) env[b] += flux[b] / rms;
    }

    // Remove the slow average (~0.4 s window) and keep only what rises above it.
    const double envRate = static_cast<double>(sampleRate) / kHop;
    const auto halfWindow = static_cast<size_t>(std::max(2.0, 0.2 * envRate));
    std::vector<double> prefix(blocks + 1, 0.0);
    for (size_t b = 0; b < blocks; ++b) prefix[b + 1] = prefix[b] + env[b];
    std::vector<double> out(blocks, 0.0);
    for (size_t b = 0; b < blocks; ++b) {
        const size_t lo = b > halfWindow ? b - halfWindow : 0;
        const size_t hi = std::min(blocks, b + halfWindow + 1);
        const double mean = (prefix[hi] - prefix[lo]) / static_cast<double>(hi - lo);
        out[b] = std::max(0.0, env[b] - mean);
    }

    // Centered box smoothing.
    std::vector<double> smooth(blocks, 0.0);
    const size_t smoothHalf = kSmoothingHops / 2;
    for (size_t b = 0; b < blocks; ++b) {
        const size_t lo = b > smoothHalf ? b - smoothHalf : 0;
        const size_t hi = std::min(blocks, b + smoothHalf + 1);
        double sum = 0.0;
        for (size_t i = lo; i < hi; ++i) sum += out[i];
        smooth[b] = sum / static_cast<double>(hi - lo);
    }
    return smooth;
}

double interpolate(const double *e, size_t n, double x) {
    if (x < 0.0) return 0.0;
    const auto i = static_cast<size_t>(x);
    if (i + 1 >= n) return 0.0;
    const double frac = x - static_cast<double>(i);
    return e[i] + (e[i + 1] - e[i]) * frac;
}

}  // namespace

BpmResult detectBpm(const float *stereo, size_t frameCount, int32_t sampleRate) {
    BpmResult result;
    if (stereo == nullptr || sampleRate <= 0) return result;
    if (static_cast<double>(frameCount) < kMinSeconds * sampleRate) return result;

    const double envRate = static_cast<double>(sampleRate) / kHop;
    const std::vector<double> fullEnv = computeOnsetEnvelope(stereo, frameCount, sampleRate);

    // Long tracks: analyze the middle - intros and outros are often beatless.
    size_t start = 0;
    size_t count = fullEnv.size();
    const auto maxBlocks = static_cast<size_t>(kMaxAnalysisSeconds * envRate);
    if (count > maxBlocks) {
        start = (count - maxBlocks) / 2;
        count = maxBlocks;
    }
    const double *env = fullEnv.data() + start;

    // Autocorrelation of the mean-removed onset curve.
    const int minLag = static_cast<int>(std::floor(envRate * 60.0 / kMaxBpm));
    const int maxLag = static_cast<int>(std::ceil(envRate * 60.0 / kMinBpm));
    const int acLimit = std::min(2 * maxLag + 2, static_cast<int>(count / 2));
    if (acLimit < 2 * minLag + 2) return result;

    double mean = 0.0;
    for (size_t n = 0; n < count; ++n) mean += env[n];
    mean /= static_cast<double>(count);
    std::vector<double> c(count);
    double r0 = 0.0;
    for (size_t n = 0; n < count; ++n) {
        c[n] = env[n] - mean;
        r0 += c[n] * c[n];
    }
    r0 /= static_cast<double>(count);
    if (r0 < 1e-9) return result;  // silence / nothing happening

    std::vector<double> ac(static_cast<size_t>(acLimit) + 1, 0.0);
    for (int lag = 1; lag <= acLimit; ++lag) {
        double sum = 0.0;
        const size_t n = count - static_cast<size_t>(lag);
        for (size_t i = 0; i < n; ++i) sum += c[i] * c[i + static_cast<size_t>(lag)];
        ac[static_cast<size_t>(lag)] = (sum / static_cast<double>(n)) / r0;
    }

    // Harmonic summation: a true beat lag also shows up at 2x and 4x the lag.
    // Picked on periodicity alone - no tempo bias, which is what caused
    // non-octave (3:2) mistakes - and folded into the reporting window below.
    int bestLag = -1;
    double bestRaw = -1.0;
    for (int lag = std::max(minLag, 2); lag <= maxLag && 2 * lag <= acLimit; ++lag) {
        double raw = ac[static_cast<size_t>(lag)] + 0.5 * ac[static_cast<size_t>(2 * lag)];
        if (4 * lag <= acLimit) raw += 0.25 * ac[static_cast<size_t>(4 * lag)];
        if (raw > bestRaw) {
            bestRaw = raw;
            bestLag = lag;
        }
    }
    if (bestLag < 0) return result;

    result.confidence = std::clamp(bestRaw / kConfidenceFullScale, 0.0, 1.0);
    if (result.confidence < kMinReportedConfidence) return result;  // no dependable beat

    // Fine search: comb of beat positions over the onset curve, tempo +-3%,
    // every phase.
    double coarseBpm = envRate * 60.0 / bestLag;
    while (coarseBpm < kWindowLowBpm) coarseBpm *= 2.0;
    while (coarseBpm >= kWindowHighBpm) coarseBpm /= 2.0;
    double bestComb = -1.0;
    double bestBpm = coarseBpm;
    double bestPhase = 0.0;
    double bestPeriod = envRate * 60.0 / coarseBpm;
    for (double bpm = coarseBpm * 0.97; bpm <= coarseBpm * 1.03; bpm += 0.05) {
        const double period = envRate * 60.0 / bpm;
        for (double phase = 0.0; phase < period; phase += 0.5) {
            double sum = 0.0;
            int beats = 0;
            for (double x = phase; x < static_cast<double>(count) - 1.0; x += period) {
                sum += interpolate(env, count, x);
                ++beats;
            }
            if (beats == 0) continue;
            const double score = sum / beats;
            if (score > bestComb) {
                bestComb = score;
                bestBpm = bpm;
                bestPhase = phase;
                bestPeriod = period;
            }
        }
    }

    // Project the beat phase back to t = 0 (analysis may start mid-track).
    const double periodSeconds = bestPeriod / envRate;
    const double firstInWindow = (static_cast<double>(start) + bestPhase) / envRate;
    // The windowed-energy detector fires when the window's leading edge
    // touches a hit - half a window EARLY. That lead is structural (it
    // follows from kEnergyWindowBlocks), so it is corrected exactly, not
    // fitted to test data.
    const double leadSeconds =
            static_cast<double>(kEnergyWindowBlocks / 2) * kHop / sampleRate;
    result.bpm = bestBpm;
    result.firstBeatSeconds = std::fmod(firstInWindow + leadSeconds, periodSeconds);
    return result;
}
