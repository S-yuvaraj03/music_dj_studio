#pragma once

#include <cstddef>
#include <limits>
#include <memory>
#include <string>
#include <vector>

#include "mix_plan.h"

/// Everything the app's Kotlin layer needs to make a mix, in a form it can
/// drive without being called back: it decodes a song when the job asks for
/// it, hands it over, and asks the job to render another second.
namespace mix {

/// What the planner needs to know about one decoded song.
struct SongAnalysis {
    double durationSeconds = 0.0;
    double bpm = 0.0;
    double confidence = 0.0;
    double firstBeatSeconds = 0.0;
    /// Integrated loudness (LUFS); NaN when the song is silent.
    double loudnessLufs = std::numeric_limits<double>::quiet_NaN();
    double samplePeak = 0.0;
    /// Where the song really starts and ends (silence cut from both ends).
    bool hasAudibleRange = false;
    double audibleStartSeconds = 0.0;
    double audibleEndSeconds = 0.0;
};

/// Turns an analysis into what the planner takes: which part of the song to
/// use. A manual trim ([manualStart] / [manualEnd] in seconds, negative =
/// none) wins; otherwise, if [autoTrim] is on, the silence at the ends is
/// cut (only where it is worth it: more than 0.3 s at the start, 0.5 s at
/// the end).
TrackInfo makeTrackInfo(const SongAnalysis &analysis, double manualStartSeconds,
                        double manualEndSeconds, bool autoTrim);

/// Resamples a decoder's raw output (any sample rate, mono or stereo) to the
/// engine format and finds its tempo. False for unusable audio.
bool analyzeSong(const float *pcm, size_t sampleCount, int sampleRate, int channelCount,
                 SongAnalysis &out);

class MixJob {
public:
    enum class Status {
        kRunning,   // call step() again
        kNeedSong,  // supply neededSong() with provideSong(), then call step() again
        kDone,      // the WAV file is complete
        kFailed,    // see error()
    };

    MixJob();
    ~MixJob();
    MixJob(const MixJob &) = delete;
    MixJob &operator=(const MixJob &) = delete;

    /// Plans the mix of [songs] (in order) and creates the WAV file at
    /// [wavPath]. False (see error()) if there is nothing to mix or the file
    /// cannot be created.
    bool begin(const std::vector<TrackInfo> &songs, const Settings &settings,
               const std::string &wavPath);

    /// Hands over song [index] exactly as the decoder produced it. Only the
    /// song the job is waiting for is accepted. False for audio that cannot
    /// be used.
    bool provideSong(int index, const float *pcm, size_t sampleCount, int sampleRate,
                     int channelCount);

    /// Renders about a second more of the mix into the file.
    Status step();

    /// Stops and closes the file (which is left on disk - the caller deletes it).
    void abort();

    int neededSong() const;
    double progress() const;  // 0..1
    double totalSeconds() const;
    const std::string &error() const;

private:
    struct Impl;
    std::unique_ptr<Impl> mImpl;
};

}  // namespace mix
