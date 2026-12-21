#include "waveform.h"

#include <algorithm>
#include <cmath>

std::vector<float> computeWaveform(const float *stereo, size_t frameCount,
                                   int sampleRate, int bucketsPerSecond) {
    std::vector<float> out;
    if (stereo == nullptr || frameCount == 0 || sampleRate <= 0 || bucketsPerSecond <= 0) {
        return out;
    }

    const size_t framesPerBucket = std::max<size_t>(
            1, static_cast<size_t>(sampleRate) / static_cast<size_t>(bucketsPerSecond));
    const size_t buckets = (frameCount + framesPerBucket - 1) / framesPerBucket;
    out.resize(buckets * 2);

    for (size_t b = 0; b < buckets; ++b) {
        const size_t first = b * framesPerBucket;
        const size_t last = std::min(frameCount, first + framesPerBucket);
        float peak = 0.0f;
        double sumSquares = 0.0;
        for (size_t f = first; f < last; ++f) {
            const float left = stereo[2 * f];
            const float right = stereo[2 * f + 1];
            peak = std::max(peak, std::max(std::fabs(left), std::fabs(right)));
            sumSquares += static_cast<double>(left) * left + static_cast<double>(right) * right;
        }
        const double samples = static_cast<double>(last - first) * 2.0;
        out[2 * b] = peak;
        out[2 * b + 1] = static_cast<float>(std::sqrt(sumSquares / samples));
    }
    return out;
}
