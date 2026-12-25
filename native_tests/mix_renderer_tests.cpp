// End-to-end tests of the mix pipeline: plan -> render. The central question:
// does the rendered audio actually have the beats lined up where the plan says?
#include "mix_renderer.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

#include "song_metrics.h"
#include "wav_writer.h"

using namespace mix;

static int g_failures = 0;
#define CHECK(cond, msg)                                       \
    do {                                                       \
        if (cond) { std::printf("ok:   %s\n", msg); }          \
        else { std::printf("FAIL: %s\n", msg); ++g_failures; } \
    } while (0)

namespace {
constexpr int kSr = 48000;
char g_msg[240];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }

class VectorSource : public TrackSource {
public:
    std::vector<std::vector<float>> tracks;
    int failIndex = -1;
    LoadResult load(int index, std::vector<float> &out) override {
        if (index == failIndex || index < 0 || index >= static_cast<int>(tracks.size())) return LoadResult::kFailed;
        out = tracks[static_cast<size_t>(index)];
        return LoadResult::kLoaded;
    }
};

/// Like the app's Kotlin side: a song is only handed over when the renderer asks for it.
class LazySource : public TrackSource {
public:
    std::vector<std::vector<float>> tracks;
    bool ready1 = false;  // song 1 is not available until this is set
    LoadResult load(int index, std::vector<float> &out) override {
        if (index == 1 && !ready1) return LoadResult::kNotReady;
        if (index < 0 || index >= static_cast<int>(tracks.size())) return LoadResult::kFailed;
        out = tracks[static_cast<size_t>(index)];
        return LoadResult::kLoaded;
    }
};

std::vector<float> stereoOf(const std::vector<double> &mono) {
    std::vector<float> st(mono.size() * 2);
    for (size_t i = 0; i < mono.size(); ++i) st[2 * i] = st[2 * i + 1] = static_cast<float>(mono[i]);
    return st;
}

/// A drum-machine-like track: one burst per beat. kind 0 = an 80 Hz thump, kind 1 = a 3 kHz click -
/// different sounds, so each deck's beats can be found separately in a mix.
std::vector<float> clickTrack(double bpm, double seconds, double firstBeat, int kind) {
    std::vector<double> mono(static_cast<size_t>(seconds * kSr), 0.0);
    const double period = 60.0 / bpm;
    for (int k = 0; firstBeat + k * period < seconds - 0.2; ++k) {
        const auto i0 = static_cast<size_t>(std::llround((firstBeat + k * period) * kSr));
        if (kind == 0) {
            for (int j = 0; j < static_cast<int>(0.12 * kSr) && i0 + j < mono.size(); ++j)
                mono[i0 + j] += 0.8 * std::exp(-j / (0.03 * kSr)) * std::sin(2.0 * M_PI * 80.0 * j / kSr);
        } else {
            for (int j = 0; j < static_cast<int>(0.03 * kSr) && i0 + j < mono.size(); ++j)
                mono[i0 + j] += 0.6 * std::exp(-j / (0.006 * kSr)) * std::sin(2.0 * M_PI * 3000.0 * j / kSr);
        }
    }
    return stereoOf(mono);
}

std::vector<float> toneTrack(double seconds, std::initializer_list<double> freqs, double amp) {
    std::vector<double> mono(static_cast<size_t>(seconds * kSr), 0.0);
    for (size_t i = 0; i < mono.size(); ++i)
        for (double f : freqs) mono[i] += amp * std::sin(2.0 * M_PI * f * static_cast<double>(i) / kSr);
    return stereoOf(mono);
}

std::vector<float> renderAll(const Plan &plan, TrackSource &source, size_t chunk = 65536) {
    MixRenderer r(plan, source);
    std::vector<float> all, piece;
    while (!r.done()) {
        if (!r.render(piece, chunk) || piece.empty()) break;
        all.insert(all.end(), piece.begin(), piece.end());
    }
    return all;
}

std::vector<float> leftOf(const std::vector<float> &st) {
    std::vector<float> m(st.size() / 2);
    for (size_t i = 0; i < m.size(); ++i) m[i] = st[2 * i];
    return m;
}

/// The plan with one deck muted from the start: only the other deck's contribution is heard.
Plan solo(Plan plan, int muteDeck) {
    Event e;
    e.time = 0.0;
    e.type = EventType::kSetGain;
    e.deck = muteDeck;
    e.value = 0.0;
    plan.events.insert(plan.events.begin(), e);
    return plan;
}

/// Where each beat starts: the first moment a burst rises above a quarter of the window's loudest sample.
std::vector<double> onsets(const std::vector<float> &left, double from, double to) {
    const auto a = static_cast<size_t>(from * kSr);
    const size_t b = std::min(left.size(), static_cast<size_t>(to * kSr));
    float peak = 0;
    for (size_t i = a; i < b; ++i) peak = std::max(peak, std::fabs(left[i]));
    const float threshold = 0.25f * peak;
    std::vector<double> out;
    double last = -1e9;
    for (size_t i = a; i < b; ++i) {
        const double t = static_cast<double>(i) / kSr;
        if (std::fabs(left[i]) >= threshold && t - last > 0.2) { out.push_back(t); last = t; }
    }
    return out;
}

double worstMiss(const std::vector<double> &from, const std::vector<double> &to) {
    double worst = 0;
    for (double f : from) {
        double best = 1e9;
        for (double t : to) best = std::fmin(best, std::fabs(f - t));
        worst = std::fmax(worst, best);
    }
    return worst;
}

double toneAmp(const std::vector<float> &left, double hz, double fromSeconds) {  // 0.1 s window: whole cycles for multiples of 10 Hz
    const auto a = static_cast<size_t>(fromSeconds * kSr);
    const double w = 2.0 * M_PI * hz / kSr, c = 2.0 * std::cos(w);
    double s1 = 0, s2 = 0;
    for (size_t i = a; i < a + 4800 && i < left.size(); ++i) { const double s = left[i] + c * s1 - s2; s2 = s1; s1 = s; }
    return 2.0 * std::sqrt(std::max(0.0, s1 * s1 + s2 * s2 - c * s1 * s2)) / 4800.0;
}

TrackInfo info(double duration, double bpm, double firstBeat) {
    TrackInfo t;
    t.durationSeconds = duration;
    t.bpm = bpm;
    t.bpmConfidence = 0.9;
    t.firstBeatSeconds = firstBeat;
    return t;
}
}  // namespace

int main() {
    std::printf("=== plumbing ===\n");
    {   // a one-song plan reproduces the song exactly
        VectorSource src;
        src.tracks.push_back(toneTrack(2.0, {440.0}, 0.5));
        Plan p;
        Event load; load.type = EventType::kLoad; load.deck = 0; load.track = 0; load.time = 0;
        Event xf; xf.type = EventType::kSetCrossfader; xf.value = 0.0; xf.curve = DjMixerCore::kCurveLinear;
        p.events = {load, xf};
        p.totalSeconds = 2.0;
        const auto out = renderAll(p, src);
        // Every frame but the last: the engine has always stopped one frame short of a track's end,
        // because interpolating a frame needs the one after it (a 21 microsecond gap).
        double err = 0;
        for (size_t i = 0; i + 2 < src.tracks[0].size(); ++i) err = std::fmax(err, std::fabs(out[i] - src.tracks[0][i]));
        CHECK(out.size() == 2u * 2 * kSr && err < 1e-6, fmt("one song, no effects: the render is the song, sample for sample (worst difference %.1e)", err));
    }
    {   // events land on their exact sample
        VectorSource src;
        src.tracks.push_back(std::vector<float>(static_cast<size_t>(3 * kSr) * 2, 0.0f));
        src.tracks.push_back(stereoOf(std::vector<double>(static_cast<size_t>(3 * kSr), 0.5)));
        Plan p;
        Event l0; l0.type = EventType::kLoad; l0.deck = 0; l0.track = 0; l0.time = 0;
        Event x0; x0.type = EventType::kSetCrossfader; x0.value = 0.0; x0.curve = DjMixerCore::kCurveLinear; x0.time = 0;
        Event x1 = x0; x1.value = 1.0; x1.time = 1.0;
        Event l1; l1.type = EventType::kLoad; l1.deck = 1; l1.track = 1; l1.time = 1.0;
        p.events = {l0, x0, x1, l1};
        p.totalSeconds = 3.0;
        const auto out = renderAll(p, src);
        CHECK(out[2 * 47999] == 0.0f && std::fabs(out[2 * 48000] - 0.5f) < 1e-6f && std::fabs(out[2 * 60000] - 0.5f) < 1e-6f,
              "a song loaded at exactly 1.000 s is silent on frame 47999 and sounding on frame 48000 (sample-accurate)");
    }
    {   // the output does not depend on how it is asked for
        VectorSource src;
        src.tracks.push_back(clickTrack(120, 30, 0.1, 0));
        src.tracks.push_back(clickTrack(124, 30, 0.37, 1));
        Settings s; s.transitionSeconds = 8;
        const Plan p = planMix({info(30, 120, 0.1), info(30, 124, 0.37)}, s);
        const auto a = renderAll(p, src, 777);
        const auto b = renderAll(p, src, 100000);
        const auto c = renderAll(p, src, 48000);
        CHECK(a.size() == b.size() && a == b && b == c, fmt("rendering in pieces of 777, 48000 or 100000 frames gives byte-identical audio (%.0f frames)", a.size() / 2.0));
        MixRenderer r(p, src);
        std::vector<float> piece;
        while (!r.done()) r.render(piece, 50000);
        CHECK(r.framesRendered() == r.totalFrames() && r.totalFrames() == static_cast<uint64_t>(std::llround(p.totalSeconds * kSr)), "the progress counter ends exactly at the planned length");
        CHECK(r.render(piece, 1000) && piece.empty(), "asking for more after the end returns nothing (and no error)");
    }
    {   // a song that is not there yet: stop, ask, and carry on exactly where it stopped
        VectorSource whole;
        whole.tracks.push_back(clickTrack(120, 30, 0.1, 0));
        whole.tracks.push_back(clickTrack(124, 30, 0.37, 1));
        Settings s; s.transitionSeconds = 8;
        const Plan p = planMix({info(30, 120, 0.1), info(30, 124, 0.37)}, s);
        const auto reference = renderAll(p, whole);

        LazySource lazy;
        lazy.tracks = whole.tracks;
        MixRenderer r(p, lazy);
        std::vector<float> piece, got;
        bool stopped = false;
        int needed = -1;
        std::string errorAtStop = "x";
        while (!r.done()) {
            if (!r.render(piece, 30000)) {
                stopped = true;
                needed = r.neededTrack();
                errorAtStop = r.error();
                break;
            }
            got.insert(got.end(), piece.begin(), piece.end());
        }
        const uint64_t stopFrame = r.framesRendered();
        CHECK(stopped && needed == 1 && errorAtStop.empty(), "a song that has not been handed over: render() stops, says it needs song 2 (index 1), and reports no error");
        CHECK(stopFrame == static_cast<uint64_t>(std::llround(p.transitions[0].start * kSr)),
              fmt("...exactly at the moment the transition starts, with every frame before it already delivered (frame %.0f)", static_cast<double>(stopFrame)));
        bool again = !r.render(piece, 1000) && r.neededTrack() == 1;
        CHECK(again, "asking again before supplying it just says the same thing");
        lazy.ready1 = true;
        while (!r.done()) {
            if (!r.render(piece, 30000)) break;
            got.insert(got.end(), piece.begin(), piece.end());
        }
        CHECK(r.done() && got == reference, "once the song is supplied the render carries on, and the whole result is byte-identical to a render that never stopped");
    }
    {   // a song that cannot be loaded stops the render with a message
        VectorSource src;
        src.tracks.push_back(clickTrack(120, 30, 0.1, 0));
        src.tracks.push_back(clickTrack(120, 30, 0.1, 1));
        src.failIndex = 1;
        Settings s; s.transitionSeconds = 8;
        const Plan p = planMix({info(30, 120, 0.1), info(30, 120, 0.1)}, s);
        MixRenderer r(p, src);
        std::vector<float> piece;
        bool ok = true;
        while (!r.done() && ok) { ok = r.render(piece, 48000); }
        CHECK(!ok && r.error() == "Could not load song 2" && r.framesRendered() > 0 && r.framesRendered() <= static_cast<uint64_t>(std::llround(p.transitions[0].start * kSr)) + 48000,
              "song 2 failing to load stops the render at its transition, with a clear message");
        std::printf("      (message was: \"%s\")\n", r.error().c_str());
    }

    std::printf("\n=== do the beats actually line up? ===\n");
    {
        VectorSource src;
        src.tracks.push_back(clickTrack(120, 50, 0.10, 0));  // thump
        src.tracks.push_back(clickTrack(124, 50, 0.37, 1));  // click
        Settings s;
        s.transitionSeconds = 16;
        const Plan matched = planMix({info(50, 120, 0.10), info(50, 124, 0.37)}, s);
        const TransitionInfo &t = matched.transitions[0];
        const double from = t.start + 0.3 * t.length, to = t.start + 0.7 * t.length;
        const auto aOn = onsets(leftOf(renderAll(solo(matched, 1), src)), from, to);
        const auto bOn = onsets(leftOf(renderAll(solo(matched, 0), src)), from, to);
        const double miss = worstMiss(bOn, aOn);
        CHECK(aOn.size() >= 8 && bOn.size() >= 8 && miss < 0.003,
              fmt("120 BPM thump + 124 BPM click, beat-matched: in the middle of the overlap every click lands within %.2f ms of a thump (%.0f beats each)", miss * 1000, bOn.size()));
        s.beatMatch = false;
        const Plan loose = planMix({info(50, 120, 0.10), info(50, 124, 0.37)}, s);
        const TransitionInfo &lt = loose.transitions[0];
        const double f2 = lt.start + 0.3 * lt.length, t2 = lt.start + 0.7 * lt.length;
        const double miss2 = worstMiss(onsets(leftOf(renderAll(solo(loose, 0), src)), f2, t2), onsets(leftOf(renderAll(solo(loose, 1), src)), f2, t2));
        CHECK(!lt.beatMatched && miss2 > 0.02, fmt("the control: with beat matching OFF the same songs drift apart by up to %.0f ms - so the test can fail", miss2 * 1000));
    }
    {
        VectorSource src;
        src.tracks.push_back(clickTrack(76, 50, 0.20, 0));
        src.tracks.push_back(clickTrack(150, 50, 0.05, 1));
        Settings s;
        s.transitionSeconds = 16;
        const Plan p = planMix({info(50, 76, 0.20), info(50, 150, 0.05)}, s);
        const TransitionInfo &t = p.transitions[0];
        const double from = t.start + 0.3 * t.length, to = t.start + 0.7 * t.length;
        const auto aOn = onsets(leftOf(renderAll(solo(p, 1), src)), from, to);
        const auto bOn = onsets(leftOf(renderAll(solo(p, 0), src)), from, to);
        const double miss = worstMiss(aOn, bOn);
        CHECK(t.octave == 2.0 && aOn.size() >= 6 && bOn.size() >= 10 && miss < 0.003,
              fmt("76 BPM into 150 BPM (an octave apart): every thump still has a click on it, within %.2f ms (%.0f thumps, %.0f clicks)", miss * 1000, aOn.size(), bOn.size()));
    }

    std::printf("\n=== bass swap and filter sweep, measured on tones ===\n");
    {
        VectorSource src;
        src.tracks.push_back(toneTrack(60, {60.0, 1000.0}, 0.3));
        src.tracks.push_back(toneTrack(60, {60.0, 1000.0}, 0.3));
        Settings s;
        s.style = TransitionStyle::kBassSwap;
        s.transitionSeconds = 16;
        const Plan p = planMix({info(60, 0, 0), info(60, 0, 0)}, s);
        const double st = p.transitions[0].start, L = p.transitions[0].length;
        const auto a = leftOf(renderAll(solo(p, 1), src));  // deck A only
        const auto b = leftOf(renderAll(solo(p, 0), src));  // deck B only
        const double bBassEarly = toneAmp(b, 60, st + 0.15 * L), bBassLate = toneAmp(b, 60, st + 0.85 * L);
        const double aBassEarly = toneAmp(a, 60, st + 0.15 * L), aBassLate = toneAmp(a, 60, st + 0.85 * L);
        const double bMidEarly = toneAmp(b, 1000, st + 0.15 * L);
        CHECK(bBassEarly < 0.02 * bBassLate && bBassLate > 0.2,
              fmt("incoming song's bass: held back early (%.4f), fully in late (%.3f)", bBassEarly, bBassLate));
        CHECK(aBassLate < 0.02 * aBassEarly && aBassEarly > 0.2,
              fmt("outgoing song's bass: full early (%.3f), gone late (%.4f)", aBassEarly, aBassLate));
        CHECK(bMidEarly > 0.05, fmt("...while the incoming song's mids are already coming in early (%.3f)", bMidEarly));
    }
    {
        VectorSource src;
        src.tracks.push_back(toneTrack(60, {100.0, 10000.0}, 0.3));
        src.tracks.push_back(toneTrack(60, {100.0, 10000.0}, 0.3));
        Settings s;
        s.style = TransitionStyle::kFilterSweep;
        s.transitionSeconds = 16;
        const Plan p = planMix({info(60, 0, 0), info(60, 0, 0)}, s);
        const double st = p.transitions[0].start, L = p.transitions[0].length;
        const auto a = leftOf(renderAll(solo(p, 1), src));
        const auto b = leftOf(renderAll(solo(p, 0), src));
        const double aTrebleEarly = toneAmp(a, 10000, st + 0.1 * L), aTrebleLate = toneAmp(a, 10000, st + 0.85 * L);
        const double bBassEarly = toneAmp(b, 100, st + 0.05 * L), bBassLate = toneAmp(b, 100, st + 0.9 * L);
        CHECK(aTrebleLate < 0.01 * aTrebleEarly && aTrebleEarly > 0.1, fmt("outgoing song closes down: its treble goes from %.3f to %.5f", aTrebleEarly, aTrebleLate));
        CHECK(bBassEarly < 0.05 * bBassLate && bBassLate > 0.1, fmt("incoming song opens up: its bass goes from %.4f (thin, high-passed) to %.3f", bBassEarly, bBassLate));
    }


    std::printf("\n=== levelling and trimming, measured on the rendered audio ===\n");
    {   // two songs 16 LU apart, brought together
        VectorSource src;
        src.tracks.push_back(toneTrack(60, {1000.0}, 0.0501));  // -26 dBFS per channel (quiet): needs +10 dB, inside the 12 dB limit
        src.tracks.push_back(toneTrack(60, {1000.0}, 0.3162));  // about -10 dBFS (loud)
        TrackInfo ta = info(60, 0, 0), tb = info(60, 0, 0);
        for (int k = 0; k < 2; ++k) {
            const metrics::Loudness l = metrics::measureLoudness(src.tracks[static_cast<size_t>(k)].data(), src.tracks[static_cast<size_t>(k)].size() / 2);
            (k == 0 ? ta : tb).loudnessLufs = l.integratedLufs;
            (k == 0 ? ta : tb).samplePeak = l.samplePeak;
        }
        Settings s; s.transitionSeconds = 8;
        const Plan leveled = planMix({ta, tb}, s);
        s.normalizeLoudness = false;
        const Plan raw = planMix({ta, tb}, s);
        auto levelOf = [&](const Plan &p, int soloDeck, double from) {
            const auto out = renderAll(solo(p, soloDeck), src);
            return metrics::measureLoudness(out.data() + static_cast<size_t>(from * kSr) * 2, static_cast<size_t>(15 * kSr)).integratedLufs;
        };
        const double lvA = levelOf(leveled, 1, 5), lvB = levelOf(leveled, 0, 70);
        const double rawA = levelOf(raw, 1, 5), rawB = levelOf(raw, 0, 70);
        CHECK(std::fabs(lvA + 16.0) < 0.3 && std::fabs(lvB + 16.0) < 0.3, fmt("levelling ON: the quiet song plays at %.2f LUFS and the loud one at %.2f (target -16)", lvA, lvB));
        CHECK(std::fabs((rawB - rawA) - 16.0) < 0.5, fmt("the control, levelling OFF: they differ by %.1f LU, as they should", rawB - rawA));
    }
    {   // a song that starts part-way in
        VectorSource src;
        std::vector<double> mono(static_cast<size_t>(40 * kSr));
        for (size_t i = 0; i < mono.size(); ++i) mono[i] = 0.5 * std::sin(2.0 * M_PI * (i < static_cast<size_t>(10 * kSr) ? 1000.0 : 2000.0) * static_cast<double>(i) / kSr);
        src.tracks.push_back(stereoOf(mono));
        TrackInfo t = info(40, 0, 0);
        t.trimStartSeconds = 10;
        const Plan p = planMix({t}, Settings());
        const auto out = leftOf(renderAll(p, src));
        const double early = toneAmp(out, 1000, 2.0), late = toneAmp(out, 2000, 2.0);
        float peakStart = 0, peakLater = 0;
        for (size_t i = 0; i < static_cast<size_t>(0.1 * kSr); ++i) peakStart = std::max(peakStart, std::fabs(out[i]));
        for (size_t i = static_cast<size_t>(2 * kSr); i < static_cast<size_t>(2.1 * kSr); ++i) peakLater = std::max(peakLater, std::fabs(out[i]));
        CHECK(late > 0.4 && early < 0.01, fmt("a song trimmed to start at 10 s begins with its second half's 2 kHz tone (2 kHz %.2f, 1 kHz %.4f)", late, early));
        CHECK(peakStart < 0.3 * peakLater, fmt("...and fades in: loudest sample in the first 0.1 s is %.3f against %.3f at 2 s", peakStart, peakLater));
    }
    {   // a last song that is cut short ends cleanly
        VectorSource src;
        src.tracks.push_back(toneTrack(60, {1000.0}, 0.5));
        TrackInfo t = info(60, 0, 0);
        t.trimEndSeconds = 30;
        const Plan p = planMix({t}, Settings());
        const auto out = leftOf(renderAll(p, src));
        auto peak = [&](double from, double to) { float m = 0; for (size_t i = static_cast<size_t>(from * kSr); i < static_cast<size_t>(to * kSr); ++i) m = std::max(m, std::fabs(out[i])); return m; };
        const float before = peak(26.5, 26.9), inFade = peak(29.5, 29.6), after = peak(30.05, 31.0);
        CHECK(out.size() == static_cast<size_t>(31 * kSr) && before > 0.45f && inFade < 0.12f && after < 1e-6f,
              fmt("a last song cut at 0:30: full level to 0:27 (%.2f), fading by 0:29.5 (%.3f), then true silence for the last second (%.1e)", before, inFade, after));
    }
    {   // beats still line up when both songs are trimmed
        VectorSource src;
        src.tracks.push_back(clickTrack(120, 50, 0.10, 0));
        src.tracks.push_back(clickTrack(124, 50, 0.37, 1));
        TrackInfo ta = info(50, 120, 0.10), tb = info(50, 124, 0.37);
        ta.trimEndSeconds = 40;
        tb.trimStartSeconds = 10;
        Settings s; s.transitionSeconds = 12;
        const Plan p = planMix({ta, tb}, s);
        const TransitionInfo &t = p.transitions[0];
        const double from = t.start + 0.3 * t.length, to = t.start + 0.7 * t.length;
        const auto aOn = onsets(leftOf(renderAll(solo(p, 1), src)), from, to);
        const auto bOn = onsets(leftOf(renderAll(solo(p, 0), src)), from, to);
        const double miss = worstMiss(bOn, aOn);
        CHECK(t.beatMatched && t.incomingStartPosition >= 10.0 && std::fabs(t.start - (40.0 - 12.0 - 2.0)) < 0.5 && aOn.size() >= 6 && bOn.size() >= 6 && miss < 0.003,
              fmt("A cut at 0:40, B starting at 0:10: the transition is at %.1f s and every click lands within %.2f ms of a thump (%.0f beats)", t.start, miss * 1000, bOn.size()));
    }
    std::printf("\n=== a whole mix to a WAV file ===\n");
    {
        VectorSource src;
        src.tracks.push_back(toneTrack(12, {440.0}, 0.4));
        src.tracks.push_back(toneTrack(12, {660.0}, 0.4));
        Settings s;
        s.transitionSeconds = 4;
        const Plan p = planMix({info(12, 0, 0), info(12, 0, 0)}, s);
        MixRenderer r(p, src);
        wav::FileWriter w;
        const bool opened = w.open("/tmp/mix_test.wav", kSr, 2);
        std::vector<float> piece;
        bool ok = opened;
        while (ok && !r.done()) ok = r.render(piece, 48000) && (piece.empty() || w.writeSamples(piece.data(), piece.size()));
        ok = w.close() && ok;
        FILE *f = std::fopen("/tmp/mix_test.wav", "rb");
        uint8_t header[44] = {};
        std::fseek(f, 0, SEEK_END);
        const long size = std::ftell(f);
        std::fseek(f, 0, SEEK_SET);
        const size_t headerRead = std::fread(header, 1, 44, f);
        std::fclose(f);
        const uint32_t dataBytes = header[40] | (header[41] << 8) | (header[42] << 16) | (static_cast<uint32_t>(header[43]) << 24);
        CHECK(ok && headerRead == 44 && size == static_cast<long>(44 + r.totalFrames() * 4) && dataBytes == r.totalFrames() * 4,
              fmt("a 2-song mix renders to a WAV file of exactly the right size (%.1f s, %.0f KB)", p.totalSeconds, size / 1024.0));
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
