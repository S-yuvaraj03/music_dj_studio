#pragma once

#include <cstddef>
#include <vector>

/// The shape of a track, for drawing: one (peak, rms) pair per time bucket.
///
/// Returns interleaved floats [peak0, rms0, peak1, rms1, ...]. A bucket
/// covers sampleRate / bucketsPerSecond frames (the last one may be shorter
/// and is measured over what it actually contains). Peak is the largest
/// absolute sample in either channel; rms is the root-mean-square of both
/// channels together. Both are in the same 0..1 scale as the audio.
///
/// Returns an empty vector for no audio or unusable parameters. Pure
/// function; one pass over the audio (about 30 ms for a 5-minute track).
/// Not for the audio callback - call it when a track loads.
std::vector<float> computeWaveform(const float *stereo, size_t frameCount,
                                   int sampleRate, int bucketsPerSecond);
