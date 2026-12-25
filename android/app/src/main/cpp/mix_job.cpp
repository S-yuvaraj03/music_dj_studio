#include "mix_job.h"

#include <map>

#include "bpm_detector.h"
#include "dj_mixer_core.h"
#include "mix_renderer.h"
#include "song_metrics.h"
#include "wav_writer.h"

namespace mix {
namespace {

// One step renders this much audio (1 s): a few milliseconds of work, so
// progress and cancellation stay responsive.
constexpr size_t kStepFrames = DjMixerCore::kSampleRate;

/// Songs the job has been handed and the plan has not used yet.
class ProvidedSongs : public TrackSource {
public:
    std::map<int, std::vector<float>> songs;

    LoadResult load(int index, std::vector<float> &out) override {
        auto it = songs.find(index);
        if (it == songs.end()) return LoadResult::kNotReady;
        out = std::move(it->second);
        songs.erase(it);  // the deck owns the audio now: nothing is held twice
        return LoadResult::kLoaded;
    }
};

}  // namespace

bool analyzeSong(const float *pcm, size_t sampleCount, int sampleRate, int channelCount,
                 SongAnalysis &out) {
    if (pcm == nullptr || sampleRate <= 0 || channelCount <= 0 ||
        sampleCount < static_cast<size_t>(channelCount)) {
        return false;
    }
    const std::vector<float> stereo =
            DjMixerCore::resampleToEngineRate(pcm, sampleCount, channelCount, sampleRate);
    if (stereo.size() < static_cast<size_t>(DjMixerCore::kChannelCount)) return false;
    const size_t frames = stereo.size() / DjMixerCore::kChannelCount;
    const BpmResult tempo = detectBpm(stereo.data(), frames, DjMixerCore::kSampleRate);
    out.durationSeconds = static_cast<double>(frames) / DjMixerCore::kSampleRate;
    out.bpm = tempo.bpm;
    out.confidence = tempo.confidence;
    out.firstBeatSeconds = tempo.firstBeatSeconds;

    const metrics::Loudness loudness = metrics::measureLoudness(stereo.data(), frames);
    out.samplePeak = loudness.samplePeak;
    out.loudnessLufs = loudness.valid ? loudness.integratedLufs
                                      : std::numeric_limits<double>::quiet_NaN();
    const metrics::AudibleRange range =
            metrics::findAudibleRange(stereo.data(), frames, DjMixerCore::kSampleRate);
    out.hasAudibleRange = range.valid;
    out.audibleStartSeconds = range.startSeconds;
    out.audibleEndSeconds = range.endSeconds;
    return true;
}

TrackInfo makeTrackInfo(const SongAnalysis &a, double manualStart, double manualEnd,
                        bool autoTrim) {
    TrackInfo t;
    t.durationSeconds = a.durationSeconds;
    t.bpm = a.bpm;
    t.bpmConfidence = a.confidence;
    t.firstBeatSeconds = a.firstBeatSeconds;
    t.loudnessLufs = a.loudnessLufs;
    t.samplePeak = a.samplePeak;

    constexpr double kMinStartCut = 0.3;
    constexpr double kMinEndCut = 0.5;
    if (manualStart >= 0.0) {
        t.trimStartSeconds = manualStart;
    } else if (autoTrim && a.hasAudibleRange && a.audibleStartSeconds > kMinStartCut) {
        t.trimStartSeconds = a.audibleStartSeconds;
    }
    if (manualEnd > 0.0) {
        t.trimEndSeconds = manualEnd;
    } else if (autoTrim && a.hasAudibleRange &&
               a.audibleEndSeconds < a.durationSeconds - kMinEndCut) {
        t.trimEndSeconds = a.audibleEndSeconds;
    }
    return t;
}

struct MixJob::Impl {
    Plan plan;
    ProvidedSongs songs;
    std::unique_ptr<MixRenderer> renderer;  // refers to [songs]
    wav::FileWriter writer;
    size_t songCount = 0;
    int needed = -1;
    bool finished = false;
    Status finalStatus = Status::kFailed;
    std::string error;

    Status fail(const std::string &message) {
        error = message;
        finished = true;
        finalStatus = Status::kFailed;
        writer.close();
        return finalStatus;
    }
};

MixJob::MixJob() : mImpl(new Impl()) {}
MixJob::~MixJob() = default;

bool MixJob::begin(const std::vector<TrackInfo> &songs, const Settings &settings,
                   const std::string &wavPath) {
    Impl &m = *mImpl;
    if (m.renderer != nullptr) {
        m.error = "This mix has already been started";
        return false;
    }
    m.plan = planMix(songs, settings);
    if (m.plan.events.empty()) {
        m.error = "There are no songs to mix";
        return false;
    }
    if (!m.writer.open(wavPath, DjMixerCore::kSampleRate, DjMixerCore::kChannelCount)) {
        m.error = "Could not create the mix file";
        return false;
    }
    m.songCount = songs.size();
    m.renderer = std::make_unique<MixRenderer>(m.plan, m.songs);
    return true;
}

bool MixJob::provideSong(int index, const float *pcm, size_t sampleCount, int sampleRate,
                         int channelCount) {
    Impl &m = *mImpl;
    if (m.renderer == nullptr || m.finished) return false;
    if (index < 0 || static_cast<size_t>(index) >= m.songCount || index != m.needed) return false;
    if (pcm == nullptr || sampleRate <= 0 || channelCount <= 0 ||
        sampleCount < static_cast<size_t>(channelCount)) {
        return false;
    }
    std::vector<float> stereo =
            DjMixerCore::resampleToEngineRate(pcm, sampleCount, channelCount, sampleRate);
    if (stereo.size() < static_cast<size_t>(DjMixerCore::kChannelCount)) return false;
    m.songs.songs[index] = std::move(stereo);
    m.needed = -1;
    return true;
}

MixJob::Status MixJob::step() {
    Impl &m = *mImpl;
    if (m.renderer == nullptr) return Status::kFailed;
    if (m.finished) return m.finalStatus;

    std::vector<float> piece;
    if (!m.renderer->render(piece, kStepFrames)) {
        if (m.renderer->error().empty() && m.renderer->neededTrack() >= 0) {
            m.needed = m.renderer->neededTrack();
            return Status::kNeedSong;
        }
        return m.fail(m.renderer->error().empty() ? "The mix could not be rendered"
                                                  : m.renderer->error());
    }
    if (!piece.empty() && !m.writer.writeSamples(piece.data(), piece.size())) {
        return m.fail("Could not write the mix file (is the phone out of space?)");
    }
    if (m.renderer->done()) {
        m.finished = true;
        if (!m.writer.close()) return m.fail("Could not finish the mix file");
        m.finalStatus = Status::kDone;
        return Status::kDone;
    }
    return Status::kRunning;
}

void MixJob::abort() {
    Impl &m = *mImpl;
    if (m.finished) return;
    m.finished = true;
    m.finalStatus = Status::kFailed;
    if (m.error.empty()) m.error = "Cancelled";
    m.writer.close();
}

int MixJob::neededSong() const { return mImpl->needed; }

double MixJob::progress() const {
    const Impl &m = *mImpl;
    if (m.renderer == nullptr || m.renderer->totalFrames() == 0) return 0.0;
    return static_cast<double>(m.renderer->framesRendered()) /
           static_cast<double>(m.renderer->totalFrames());
}

double MixJob::totalSeconds() const { return mImpl->plan.totalSeconds; }
const std::string &MixJob::error() const { return mImpl->error; }

}  // namespace mix
