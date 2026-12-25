#include "song_metrics.h"

#include <algorithm>
#include <cmath>
#include <vector>

namespace metrics {
namespace {

// Transposed direct form II.
struct Biquad {
    double b0, b1, b2, a1, a2;
    double z1 = 0.0, z2 = 0.0;
    double process(double x) {
        const double y = b0 * x + z1;
        z1 = b1 * x - a1 * y + z2;
        z2 = b2 * x - a2 * y;
        return y;
    }
};

// ITU-R BS.1770-4 K-weighting at 48 kHz: a high-frequency shelf (the head's
// effect), then a high-pass (low frequencies matter less).
Biquad shelf() {
    return {1.53512485958697, -2.69169618940638, 1.19839281085285,
            -1.69065929318241, 0.73248077421585};
}
Biquad highPass() {
    return {1.0, -2.0, 1.0, -1.99004745483398, 0.99007225036621};
}

constexpr size_t kSubBlockFrames = kSampleRate / 10;  // 100 ms
constexpr double kAbsoluteGateLufs = -70.0;
constexpr double kRelativeGateLu = -10.0;

double lufsOf(double meanSquare) { return -0.691 + 10.0 * std::log10(meanSquare); }

}  // namespace

Loudness measureLoudness(const float *stereo, size_t frames) {
    Loudness result;
    if (stereo == nullptr) return result;

    double peak = 0.0;
    for (size_t i = 0; i < frames * 2; ++i) peak = std::max(peak, static_cast<double>(std::fabs(stereo[i])));
    result.samplePeak = peak;

    // Energy of every 100 ms piece (both channels' mean squares added).
    Biquad shelfL = shelf(), shelfR = shelf(), hpL = highPass(), hpR = highPass();
    std::vector<double> sub;
    sub.reserve(frames / kSubBlockFrames + 1);
    double sum = 0.0;
    size_t inSub = 0;
    for (size_t f = 0; f < frames; ++f) {
        const double l = hpL.process(shelfL.process(stereo[2 * f]));
        const double r = hpR.process(shelfR.process(stereo[2 * f + 1]));
        sum += l * l + r * r;
        if (++inSub == kSubBlockFrames) {
            sub.push_back(sum / static_cast<double>(kSubBlockFrames));
            sum = 0.0;
            inSub = 0;
        }
    }  // a trailing piece shorter than 100 ms is not a whole block: dropped

    // 400 ms blocks, a new one every 100 ms.
    std::vector<double> blocks;
    for (size_t k = 0; k + 4 <= sub.size(); ++k) {
        blocks.push_back((sub[k] + sub[k + 1] + sub[k + 2] + sub[k + 3]) / 4.0);
    }

    // Absolute gate, then the relative gate from what is left.
    double total = 0.0;
    size_t count = 0;
    for (double z : blocks) {
        if (z > 0.0 && lufsOf(z) > kAbsoluteGateLufs) { total += z; ++count; }
    }
    if (count == 0) return result;
    const double relativeGate = lufsOf(total / static_cast<double>(count)) + kRelativeGateLu;
    total = 0.0;
    count = 0;
    for (double z : blocks) {
        if (z > 0.0 && lufsOf(z) > kAbsoluteGateLufs && lufsOf(z) > relativeGate) { total += z; ++count; }
    }
    if (count == 0) return result;
    result.valid = true;
    result.integratedLufs = lufsOf(total / static_cast<double>(count));
    return result;
}

AudibleRange findAudibleRange(const float *stereo, size_t frames, int sampleRate,
                              double thresholdDb) {
    AudibleRange range;
    if (stereo == nullptr || sampleRate <= 0 || frames == 0) return range;
    const size_t window = static_cast<size_t>(sampleRate) / 100;  // 10 ms
    if (window == 0) return range;
    const double threshold = std::pow(10.0, thresholdDb / 20.0);
    const size_t windows = frames / window;
    std::vector<char> audible(windows, 0);
    for (size_t w = 0; w < windows; ++w) {
        float peak = 0.0f;
        for (size_t i = w * window * 2; i < (w + 1) * window * 2; ++i) peak = std::max(peak, std::fabs(stereo[i]));
        audible[w] = peak >= threshold ? 1 : 0;
    }
    constexpr size_t kRun = 3;
    long first = -1, last = -1;
    for (size_t w = 0; w + kRun <= windows; ++w) {
        if (audible[w] && audible[w + 1] && audible[w + 2]) {
            if (first < 0) first = static_cast<long>(w);
            last = static_cast<long>(w + kRun - 1);  // the end of the latest run seen
        }
    }
    if (first < 0) return range;
    const double duration = static_cast<double>(frames) / sampleRate;
    const double windowSeconds = static_cast<double>(window) / sampleRate;
    range.valid = true;
    range.startSeconds = std::max(0.0, static_cast<double>(first) * windowSeconds - 0.05);
    range.endSeconds = std::min(duration, static_cast<double>(last + 1) * windowSeconds + 0.25);
    return range;
}

}  // namespace metrics
