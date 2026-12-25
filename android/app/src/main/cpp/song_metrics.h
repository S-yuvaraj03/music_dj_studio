#pragma once

#include <cstddef>

/// Measurements of one decoded song that the Mix Creator uses to level
/// songs against each other and to cut silence from their ends.
namespace metrics {

/// Engine sample rate. The loudness filters below are designed for it.
constexpr int kSampleRate = 48000;

struct Loudness {
    /// False when there is nothing to measure: shorter than 400 ms, or
    /// silent (everything below the -70 LUFS gate).
    bool valid = false;
    /// Integrated loudness in LUFS.
    double integratedLufs = 0.0;
    /// Loudest sample magnitude, 0..1+ (1.0 = full scale).
    double samplePeak = 0.0;
};

/// Integrated loudness of interleaved stereo audio at 48 kHz, as defined by
/// ITU-R BS.1770-4 (the basis of EBU R128): K-weighting, 400 ms blocks with
/// 75% overlap, an absolute gate at -70 LUFS and a relative gate 10 LU below
/// the loudness of what passed the first one. That is what streaming
/// services use to level songs, so "-16" here means what it means there.
Loudness measureLoudness(const float *stereo, size_t frames);

struct AudibleRange {
    bool valid = false;
    double startSeconds = 0.0;
    double endSeconds = 0.0;
};

/// Where the song really starts and ends: the first and last moment its
/// level is above [thresholdDb] (dBFS peak, in 10 ms windows, and for at
/// least three windows in a row, so a single click in the silence does not
/// count). Padded by 50 ms before and 250 ms after so nothing is clipped.
/// Not valid when the whole song is below the threshold.
AudibleRange findAudibleRange(const float *stereo, size_t frames, int sampleRate,
                              double thresholdDb = -50.0);

}  // namespace metrics
