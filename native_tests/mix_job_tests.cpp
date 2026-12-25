// MixJob is driven here exactly the way the app's Kotlin side drives it: it
// asks for a song, gets the decoder's raw output, asks the job for another
// second of mix - until the WAV file is done.
#include "mix_job.h"

#include <cmath>
#include <cstdio>
#include <vector>

#include "dj_mixer_core.h"
#include "mix_renderer.h"

using namespace mix;

static int g_failures = 0;
#define CHECK(cond, msg)                                       \
    do {                                                       \
        if (cond) { std::printf("ok:   %s\n", msg); }          \
        else { std::printf("FAIL: %s\n", msg); ++g_failures; } \
    } while (0)

namespace {
char g_msg[240];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }

/// What a decoder hands over: mono, 44.1 kHz, one kick per beat.
std::vector<float> kickTrack(double bpm, double seconds, double firstBeat, int sampleRate = 44100) {
    std::vector<float> pcm(static_cast<size_t>(seconds * sampleRate), 0.0f);
    const double period = 60.0 / bpm;
    for (int k = 0; firstBeat + k * period < seconds - 0.3; ++k) {
        const auto i0 = static_cast<size_t>(std::llround((firstBeat + k * period) * sampleRate));
        for (int j = 0; j < static_cast<int>(0.15 * sampleRate) && i0 + j < pcm.size(); ++j) {
            const double t = static_cast<double>(j) / sampleRate;
            pcm[i0 + j] += static_cast<float>(0.8 * std::exp(-t / 0.04) * std::sin(2.0 * M_PI * (60.0 + 90.0 * std::exp(-t / 0.02)) * t));
        }
    }
    return pcm;
}

std::vector<uint8_t> readFile(const char *path) {
    std::vector<uint8_t> bytes;
    if (FILE *f = std::fopen(path, "rb")) {
        uint8_t buf[65536]; size_t n;
        while ((n = std::fread(buf, 1, sizeof buf, f)) > 0) bytes.insert(bytes.end(), buf, buf + n);
        std::fclose(f);
    }
    return bytes;
}

TrackInfo asTrackInfo(const SongAnalysis &a) {
    TrackInfo t;
    t.durationSeconds = a.durationSeconds;
    t.bpm = a.bpm;
    t.bpmConfidence = a.confidence;
    t.firstBeatSeconds = a.firstBeatSeconds;
    return t;
}

struct Raw { std::vector<float> pcm; int rate; int channels; };

class RawSource : public TrackSource {  // the reference: the same songs, resampled the same way, handed over up front
public:
    std::vector<std::vector<float>> songs;
    LoadResult load(int index, std::vector<float> &out) override { out = songs[static_cast<size_t>(index)]; return LoadResult::kLoaded; }
};
}  // namespace

int main() {
    std::printf("=== analyzeSong (a decoder's raw output -> tempo) ===\n");
    const Raw a{kickTrack(120, 40, 0.10), 44100, 1};
    const Raw b{kickTrack(122, 40, 0.30), 44100, 1};
    const Raw c{kickTrack(118, 40, 0.20), 44100, 1};
    SongAnalysis ana{};
    {
        const bool ok = analyzeSong(a.pcm.data(), a.pcm.size(), a.rate, a.channels, ana);
        CHECK(ok && std::fabs(ana.durationSeconds - 40.0) < 0.01, fmt("a 40 s mono 44.1 kHz song: duration %.3f s after resampling to the engine format", ana.durationSeconds));
        CHECK(std::fabs(ana.bpm - 120.0) < 1.0 && ana.confidence >= 0.3, fmt("...tempo %.2f BPM (120 expected), confidence %.2f", ana.bpm, ana.confidence));
        CHECK(std::fabs(ana.firstBeatSeconds - 0.10) < 0.03, fmt("...first beat at %.3f s (0.100 expected)", ana.firstBeatSeconds));
        SongAnalysis dummy{};
        CHECK(!analyzeSong(nullptr, 100, 44100, 1, dummy) && !analyzeSong(a.pcm.data(), a.pcm.size(), 0, 1, dummy) &&
              !analyzeSong(a.pcm.data(), a.pcm.size(), 44100, 0, dummy) && !analyzeSong(a.pcm.data(), 1, 44100, 2, dummy),
              "null audio, a zero sample rate, zero channels and less than one frame are all refused");
    }


    std::printf("\n=== the new measurements through analyzeSong, and trims through makeTrackInfo ===\n");
    {
        std::vector<float> pcm(static_cast<size_t>(15 * 44100), 0.0f);
        for (size_t i = static_cast<size_t>(2 * 44100); i < static_cast<size_t>(12 * 44100); ++i)
            pcm[i] = static_cast<float>(0.0708 * std::sin(2.0 * M_PI * 1000.0 * static_cast<double>(i) / 44100.0));   // -23 dBFS
        SongAnalysis m{};
        const bool ok = analyzeSong(pcm.data(), pcm.size(), 44100, 1, m);
        CHECK(ok && std::fabs(m.loudnessLufs + 23.0) < 0.3 && std::fabs(m.samplePeak - 0.0708) < 0.002,
              fmt("a mono 44.1 kHz song with a -23 dBFS tone measures %.2f LUFS and peak %.4f after resampling", m.loudnessLufs, m.samplePeak));
        CHECK(m.hasAudibleRange && m.audibleStartSeconds > 1.9 && m.audibleStartSeconds < 2.0 && m.audibleEndSeconds > 12.2 && m.audibleEndSeconds < 12.4,
              fmt("...and finds the sound from %.2f s to %.2f s (2 s of silence at the start, 3 s at the end)", m.audibleStartSeconds, m.audibleEndSeconds));
        std::vector<float> quiet(static_cast<size_t>(5 * 44100), 0.0f);
        SongAnalysis q{};
        CHECK(analyzeSong(quiet.data(), quiet.size(), 44100, 1, q) && std::isnan(q.loudnessLufs) && !q.hasAudibleRange, "a silent song analyses fine: no loudness, no audible range");

        TrackInfo auto_ = makeTrackInfo(m, -1.0, -1.0, true);
        CHECK(std::fabs(auto_.trimStartSeconds - m.audibleStartSeconds) < 1e-12 && std::fabs(auto_.trimEndSeconds - m.audibleEndSeconds) < 1e-12, "auto trim: the silence at both ends is cut");
        TrackInfo none = makeTrackInfo(m, -1.0, -1.0, false);
        CHECK(none.trimStartSeconds == 0.0 && none.trimEndSeconds == 0.0, "auto trim off: nothing is cut");
        TrackInfo manual = makeTrackInfo(m, 30.0, 100.0, true);
        CHECK(manual.trimStartSeconds == 30.0 && manual.trimEndSeconds == 100.0, "a manual trim beats the automatic one");
        TrackInfo halfManual = makeTrackInfo(m, 30.0, -1.0, true);
        CHECK(halfManual.trimStartSeconds == 30.0 && std::fabs(halfManual.trimEndSeconds - m.audibleEndSeconds) < 1e-12, "a manual start with no manual end: the end is still auto-trimmed");
        SongAnalysis clean = m;
        clean.audibleStartSeconds = 0.2;
        clean.audibleEndSeconds = clean.durationSeconds - 0.3;
        TrackInfo small = makeTrackInfo(clean, -1.0, -1.0, true);
        CHECK(small.trimStartSeconds == 0.0 && small.trimEndSeconds == 0.0, "silence shorter than 0.3 s at the start / 0.5 s at the end is not worth cutting");
        SongAnalysis blank = m;
        blank.hasAudibleRange = false;
        CHECK(makeTrackInfo(blank, -1.0, -1.0, true).trimEndSeconds == 0.0 && std::isnan(makeTrackInfo(q, -1.0, -1.0, true).loudnessLufs), "no audible range: no trim; an unmeasured loudness stays unmeasured (NaN)");
    }
    SongAnalysis an[3];
    const Raw *raws[3] = {&a, &b, &c};
    std::vector<TrackInfo> infos;
    for (int i = 0; i < 3; ++i) { analyzeSong(raws[i]->pcm.data(), raws[i]->pcm.size(), 44100, 1, an[i]); infos.push_back(asTrackInfo(an[i])); }
    Settings settings;
    settings.style = TransitionStyle::kBassSwap;
    settings.transitionSeconds = 8;

    std::printf("\n=== the whole protocol, the way Kotlin drives it ===\n");
    const char *path = "/tmp/mix_job_test.wav";
    uint64_t expectedFrames = 0;
    {
        MixJob job;
        CHECK(job.begin(infos, settings, path), "begin: 3 songs planned and the file created");
        expectedFrames = static_cast<uint64_t>(std::llround(job.totalSeconds() * DjMixerCore::kSampleRate));
        std::vector<int> asked;
        int steps = 0;
        MixJob::Status st = MixJob::Status::kRunning;
        bool wrongRejected = true, doubleRejected = true, badRejected = true;
        double lastProgress = -1;
        bool progressMonotonic = true;
        while (st != MixJob::Status::kDone && st != MixJob::Status::kFailed && steps < 100000) {
            st = job.step();
            ++steps;
            if (job.progress() < lastProgress - 1e-12) progressMonotonic = false;
            lastProgress = job.progress();
            if (st == MixJob::Status::kNeedSong) {
                const int idx = job.neededSong();
                asked.push_back(idx);
                const Raw &r = *raws[idx];
                if (job.provideSong((idx + 1) % 3, r.pcm.data(), r.pcm.size(), r.rate, r.channels)) wrongRejected = false;   // not the one it asked for
                if (job.provideSong(idx, nullptr, 0, r.rate, r.channels) || job.provideSong(idx, r.pcm.data(), 1, r.rate, 2)) badRejected = false;
                if (!job.provideSong(idx, r.pcm.data(), r.pcm.size(), r.rate, r.channels)) { std::printf("      provide failed for %d\n", idx); break; }
                if (job.provideSong(idx, r.pcm.data(), r.pcm.size(), r.rate, r.channels)) doubleRejected = false;           // already has it
            }
        }
        CHECK(st == MixJob::Status::kDone, fmt("the job finishes (%.0f steps of about a second each)", steps));
        CHECK(asked == std::vector<int>({0, 1, 2}), "it asked for the songs in order 1, 2, 3 - each exactly once, only when needed");
        CHECK(wrongRejected && badRejected && doubleRejected, "a song it did not ask for, unusable audio, and a second copy of a song are all refused");
        CHECK(progressMonotonic && std::fabs(job.progress() - 1.0) < 1e-9, "progress only ever goes up and ends at exactly 100%");
        CHECK(job.step() == MixJob::Status::kDone && job.step() == MixJob::Status::kDone, "stepping a finished job just says done again");
    }
    const auto wav = readFile(path);
    const uint32_t dataBytes = wav.size() >= 44 ? (wav[40] | (wav[41] << 8) | (wav[42] << 16) | (static_cast<uint32_t>(wav[43]) << 24)) : 0;
    CHECK(wav.size() == 44 + expectedFrames * 4 && dataBytes == expectedFrames * 4,
          fmt("the WAV file is exactly the planned length (%.1f s, %.1f MB)", static_cast<double>(expectedFrames) / DjMixerCore::kSampleRate, wav.size() / 1048576.0));

    std::printf("\n=== is the file really the mix? ===\n");
    {
        RawSource ref;
        for (int i = 0; i < 3; ++i) ref.songs.push_back(DjMixerCore::resampleToEngineRate(raws[i]->pcm.data(), raws[i]->pcm.size(), raws[i]->channels, raws[i]->rate));
        const Plan plan = planMix(infos, settings);
        MixRenderer r(plan, ref);
        std::vector<float> piece;
        size_t pos = 0;
        double worst = 0;
        size_t compared = 0;
        float peak = 0;
        while (!r.done() && r.render(piece, 48000)) {
            for (float v : piece) {
                if (44 + (pos + 1) * 2 > wav.size()) break;
                const int16_t pcm = static_cast<int16_t>(wav[44 + pos * 2] | (wav[45 + pos * 2] << 8));
                worst = std::fmax(worst, std::fabs(pcm - std::fmax(-1.0f, std::fmin(1.0f, v)) * 32767.0));
                peak = std::fmax(peak, std::fabs(v));
                ++pos; ++compared;
            }
        }
        CHECK(compared == expectedFrames * 2 && worst <= 2.0, fmt("every one of the %.0f samples in the file matches a direct render of the same plan to within 2 steps of 16-bit (worst %.2f)", static_cast<double>(compared), worst));
        CHECK(peak > 0.3, fmt("...and the mix is not silent (peak %.2f)", peak));
    }

    std::printf("\n=== things that go wrong ===\n");
    {
        MixJob none;
        CHECK(!none.begin({}, settings, "/tmp/mix_job_none.wav") && none.error() == "There are no songs to mix" && none.step() == MixJob::Status::kFailed, "no songs: begin fails with a clear message, and step() agrees");
        MixJob badPath;
        CHECK(!badPath.begin(infos, settings, "/nonexistent_dir_xyz/mix.wav") && badPath.error() == "Could not create the mix file", "an unwritable file path: begin fails with a clear message");
        MixJob twice;
        twice.begin(infos, settings, "/tmp/mix_job_twice.wav");
        CHECK(!twice.begin(infos, settings, "/tmp/mix_job_twice2.wav"), "starting the same job twice is refused");
        MixJob notStarted;
        CHECK(notStarted.step() == MixJob::Status::kFailed && !notStarted.provideSong(0, a.pcm.data(), a.pcm.size(), 44100, 1), "a job that was never begun fails safely");
        TrackInfo zero; // no length
        MixJob zeroLen;
        CHECK(!zeroLen.begin({zero, zero}, settings, "/tmp/mix_job_zero.wav"), "songs with no length are refused (nothing is guessed)");
    }
    {   // cancel part-way (the memory and file handling is checked by the sanitizers)
        MixJob job;
        job.begin(infos, settings, "/tmp/mix_job_cancel.wav");
        MixJob::Status st = job.step();
        if (st == MixJob::Status::kNeedSong) job.provideSong(0, a.pcm.data(), a.pcm.size(), 44100, 1);
        for (int i = 0; i < 5; ++i) st = job.step();
        const double at = job.progress();
        job.abort();
        CHECK(at > 0.0 && at < 1.0 && job.step() == MixJob::Status::kFailed && job.error() == "Cancelled", fmt("cancelling at %.0f%% stops the job cleanly (it reports Cancelled)", at * 100));
        CHECK(readFile("/tmp/mix_job_cancel.wav").size() >= 44, "...and leaves a file for the caller to delete");
    }
    {   // a song that cannot be used does not wedge the job
        MixJob job;
        job.begin(infos, settings, "/tmp/mix_job_retry.wav");
        job.step();
        const bool bad = job.provideSong(0, a.pcm.data(), 1, 44100, 2);
        const bool stillNeeded = job.neededSong() == 0;
        const bool good = job.provideSong(0, a.pcm.data(), a.pcm.size(), 44100, 1);
        CHECK(!bad && stillNeeded && good, "unusable audio is refused, the job still wants the song, and good audio is then accepted");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
