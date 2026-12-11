#pragma once

#include <cstddef>
#include <cstdint>

/// Result of tempo analysis. `bpm` is 0 when no reliable tempo was found.
struct BpmResult {
    double bpm = 0.0;
    /// 0..1 - how strongly periodic the track is. Low for ambient / free
    /// tempo material, high for a steady beat. Shown to the user so a
    /// shaky estimate is never presented as fact.
    double confidence = 0.0;
    /// Time of the first beat, in seconds from the start of the track
    /// (0 <= value < one beat period). Assumes a constant tempo.
    double firstBeatSeconds = 0.0;
};

/// Estimates the tempo of interleaved stereo float audio.
///
/// Method: level-normalize -> onset curve from three frequency bands
/// (increases of windowed log-energy, gated) -> autocorrelation with
/// harmonic summation -> fold the winner into a 75-150 BPM window by octaves
/// -> fine search on a beat comb for the exact tempo and beat phase.
///
/// Known limits, stated plainly:
///  - constant tempo only;
///  - octave ambiguity is inherent: the result is folded into [75, 150), so a
///    true 160 BPM track comes back as 80 and a true 70 BPM track as 140 -
///    the UI offers a x2 / /2 correction;
///  - tracks under ~8 seconds, silence and beatless material return bpm = 0;
///  - verified on synthetic drum tracks only - real music may behave worse.
///
/// Pure function - no platform dependencies. NOT real-time safe: call it when
/// a track loads, never from the audio callback.
BpmResult detectBpm(const float *stereo, size_t frameCount, int32_t sampleRate);
