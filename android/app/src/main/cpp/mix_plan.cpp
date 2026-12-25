#include "mix_plan.h"

#include <algorithm>
#include <cmath>

#include "dj_mixer_core.h"

namespace mix {
namespace {

// How often the crossfader / filter moves are written during a transition.
constexpr double kStepSeconds = 0.02;
constexpr double kMinTransitionSeconds = 2.0;
constexpr double kMaxTransitionSeconds = 600.0;
// A transition may use at most this share of either song.
constexpr double kMaxShareOfTrack = 0.45;
// A song plays alone for at least this long between two transitions.
constexpr double kMinSoloSeconds = 1.0;
// A deck's EQ / filter are put back to neutral this long after it is paused
// (after its fade-out), so it is clean when it is next used.
constexpr double kResetDelaySeconds = 0.05;
// A trimmed part shorter than this is not a usable trim: the whole song is used.
constexpr double kMinRegionSeconds = 4.0;
// A song cut by less than this at its start / end gets no fade.
constexpr double kStartFadeWorthwhileSeconds = 0.3;
constexpr double kEndFadeWorthwhileSeconds = 0.5;

struct Region {
    double start;
    double end;
};

Event make(double time, EventType type, int deck) {
    Event e;
    e.time = time;
    e.type = type;
    e.deck = deck;
    return e;
}

Region regionOf(const TrackInfo &t) {
    double start = std::isfinite(t.trimStartSeconds)
                           ? std::clamp(t.trimStartSeconds, 0.0, t.durationSeconds)
                           : 0.0;
    double end = (std::isfinite(t.trimEndSeconds) && t.trimEndSeconds > 0.0)
                         ? std::min(t.trimEndSeconds, t.durationSeconds)
                         : t.durationSeconds;
    if (end - start < kMinRegionSeconds) {  // not a usable trim: use the whole song
        start = 0.0;
        end = t.durationSeconds;
    }
    return {start, end};
}

/// The fixed gain that brings a song to the target loudness - within the
/// boost / cut limits, and never so much that its loudest sample passes the
/// ceiling. 1.0 when levelling is off or the song was not measured.
double levellingGain(const TrackInfo &t, const Settings &s) {
    if (!s.normalizeLoudness || !std::isfinite(t.loudnessLufs)) return 1.0;
    const double db = std::clamp(s.targetLufs - t.loudnessLufs, -std::fabs(s.maxCutDb), std::fabs(s.maxBoostDb));
    double gain = std::pow(10.0, db / 20.0);
    if (t.samplePeak > 1e-6) gain = std::min(gain, s.peakCeiling / t.samplePeak);
    return gain;
}

}  // namespace

Plan planMix(const std::vector<TrackInfo> &tracks, const Settings &settings) {
    Plan plan;
    const size_t n = tracks.size();
    if (n == 0) return plan;
    for (const TrackInfo &t : tracks) {
        if (!(t.durationSeconds > 0.0) || !std::isfinite(t.durationSeconds)) return plan;
    }

    plan.trackStart.assign(n, 0.0);
    plan.trackEnd.assign(n, 0.0);
    plan.trackRate.assign(n, 1.0);
    std::vector<Region> regions;
    for (const TrackInfo &t : tracks) {
        const Region r = regionOf(t);
        regions.push_back(r);
        plan.trackRegionStart.push_back(r.start);
        plan.trackRegionEnd.push_back(r.end);
        plan.trackTrim.push_back(levellingGain(t, settings));
    }
    std::vector<double> startPosition(n, 0.0);  // where in its own time each song starts
    startPosition[0] = regions[0].start;

    auto add = [&plan](const Event &e) { plan.events.push_back(e); };
    auto setCrossfader = [&](double t, double position, int curve) {
        Event e = make(t, EventType::kSetCrossfader, 0);
        e.value = position;
        e.curve = curve;
        add(e);
    };
    auto setFilter = [&](double t, int deck, double value) {
        Event e = make(t, EventType::kSetFilter, deck);
        e.value = value;
        add(e);
    };
    auto setKill = [&](double t, int deck, int band, bool kill) {
        Event e = make(t, EventType::kSetEqKill, deck);
        e.band = band;
        e.flag = kill;
        add(e);
    };
    auto setTrim = [&](double t, int deck, double gain) {
        Event e = make(t, EventType::kSetTrim, deck);
        e.value = gain;
        add(e);
    };
    auto setDeckGain = [&](double t, int deck, double gain) {
        Event e = make(t, EventType::kSetGain, deck);
        e.value = gain;
        add(e);
    };
    auto neutralize = [&](double t, int deck) {
        for (int band = 0; band < DjMixerCore::kEqBandCount; ++band) {
            setKill(t, deck, band, false);
            Event e = make(t, EventType::kSetEqGain, deck);
            e.band = band;
            e.value = 0.0;
            add(e);
        }
        setFilter(t, deck, 0.0);
    };

    // The bass swap needs both songs at full volume in the middle; the other
    // styles use the equal-power curve.
    const int curve = settings.style == TransitionStyle::kBassSwap
                              ? DjMixerCore::kCurveFullCenter
                              : DjMixerCore::kCurveEqualPower;

    // The first song starts the mix, on deck A, with the crossfader on its
    // side - fading in if it starts part-way into the song.
    {
        setTrim(0.0, 0, plan.trackTrim[0]);
        const bool fadeIn = regions[0].start > kStartFadeWorthwhileSeconds && settings.startFadeSeconds > 0.0;
        if (fadeIn) setDeckGain(0.0, 0, 0.0);
        Event load = make(0.0, EventType::kLoad, 0);
        load.track = 0;
        load.startPosition = regions[0].start;
        add(load);
        setCrossfader(0.0, 0.0, curve);
        if (fadeIn) {
            const int steps = std::max(1, static_cast<int>(std::ceil(settings.startFadeSeconds / kStepSeconds)));
            for (int s = 1; s <= steps; ++s) {
                setDeckGain(settings.startFadeSeconds * s / steps, 0, static_cast<double>(s) / steps);
            }
        }
    }

    double lastTransitionLength = 0.0;  // the transition that brought the current song in

    for (size_t i = 0; i + 1 < n; ++i) {
        const TrackInfo &out = tracks[i];
        const TrackInfo &in = tracks[i + 1];
        const Region &inRegion = regions[i + 1];
        const int outDeck = static_cast<int>(i % 2);
        const int inDeck = 1 - outDeck;
        const double outStart = plan.trackStart[i];
        const double outRate = plan.trackRate[i];
        const double outEnd = outStart + (regions[i].end - startPosition[i]) / outRate;
        plan.trackEnd[i] = outEnd;
        const double played = outEnd - outStart;

        // How long the transition can be.
        double length = std::clamp(settings.transitionSeconds, kMinTransitionSeconds,
                                   kMaxTransitionSeconds);
        length = std::min({length, kMaxShareOfTrack * (inRegion.end - inRegion.start),
                           kMaxShareOfTrack * played});
        length = std::max(length, 0.2);

        // When it can start: after the previous transition on this song is over
        // (plus a moment alone), and early enough to finish before the song ends.
        double lo = outStart + lastTransitionLength + kMinSoloSeconds;
        double hi = outEnd - length;
        if (hi < lo) lo = outStart + lastTransitionLength;  // no room for a solo
        if (hi < lo) {                                       // still no room: shorten
            length = std::max(0.2, outEnd - lo);
            hi = std::max(lo, outEnd - length);
        }
        const double desired = std::clamp(outEnd - length - settings.outroSeconds, lo, hi);

        // Beat matching: choose the incoming speed, and start it on one of the
        // outgoing song's beats so the two beat grids coincide.
        double start = desired;
        double rate = 1.0;
        double octave = 1.0;
        double incomingStart = inRegion.start;
        bool matched = false;
        const bool outKnown = out.bpm > 0.0 && out.bpmConfidence >= settings.minTempoConfidence;
        const bool inKnown = in.bpm > 0.0 && in.bpmConfidence >= settings.minTempoConfidence;
        if (settings.beatMatch && outKnown && inKnown) {
            const double bpmOut = out.bpm * outRate;  // the tempo actually heard
            double bestError = 1e9;
            double bestRate = 1.0;
            double bestOctave = 1.0;
            // Tempo detection is blind to octaves: 75 and 150 BPM are the same
            // groove. Try matching beat-for-beat, double-time and half-time.
            for (double candidate : {1.0, 2.0, 0.5}) {
                const double r = bpmOut * candidate / in.bpm;
                const double error = std::fabs(r - 1.0);
                if (error < bestError) {
                    bestError = error;
                    bestRate = r;
                    bestOctave = candidate;
                }
            }
            if (bestError <= settings.maxRateChange) {
                const double period = 60.0 / bpmOut;  // outgoing beat length on the timeline
                const double firstBeat =
                        outStart + (out.firstBeatSeconds - startPosition[i]) / outRate;
                double beat = firstBeat + std::round((desired - firstBeat) / period) * period;
                while (beat < lo - 1e-9) beat += period;
                while (beat > hi + 1e-9 && beat - period >= lo - 1e-9) beat -= period;

                // The incoming song starts on its own first beat at or after
                // the start of the part that is used.
                const double inPeriod = 60.0 / in.bpm;
                double inBeat = in.firstBeatSeconds +
                                std::ceil((inRegion.start - in.firstBeatSeconds) / inPeriod - 1e-9) * inPeriod;
                while (inBeat < 0.0) inBeat += inPeriod;

                if (beat >= lo - 1e-9 && beat <= hi + 1e-9 && inBeat < inRegion.end - 2.0) {
                    matched = true;
                    start = beat;
                    rate = bestRate;
                    octave = bestOctave;
                    incomingStart = inBeat;
                }
            }
        }

        plan.trackStart[i + 1] = start;
        plan.trackRate[i + 1] = rate;
        startPosition[i + 1] = incomingStart;
        TransitionInfo info;
        info.fromTrack = static_cast<int>(i);
        info.toTrack = static_cast<int>(i + 1);
        info.start = start;
        info.length = length;
        info.incomingRate = rate;
        info.incomingStartPosition = incomingStart;
        info.beatMatched = matched;
        info.octave = octave;
        plan.transitions.push_back(info);

        const double outSide = outDeck == 0 ? 0.0 : 1.0;  // crossfader position of the outgoing deck
        const double inSide = 1.0 - outSide;

        // Prepare the incoming deck, then start it (it is silent: the crossfader
        // is still on the outgoing side).
        {
            Event e = make(start, EventType::kSetRate, inDeck);
            e.value = rate;
            add(e);
        }
        setTrim(start, inDeck, plan.trackTrim[i + 1]);
        if (settings.style == TransitionStyle::kBassSwap) {
            setKill(start, inDeck, DjMixerCore::kEqLow, true);
        } else if (settings.style == TransitionStyle::kFilterSweep) {
            setFilter(start, inDeck, 1.0);
        }
        {
            Event load = make(start, EventType::kLoad, inDeck);
            load.track = static_cast<int>(i + 1);
            load.startPosition = incomingStart;
            add(load);
        }

        // The transition itself.
        const int steps = std::max(1, static_cast<int>(std::ceil(length / kStepSeconds)));
        for (int s = 0; s <= steps; ++s) {
            const double u = static_cast<double>(s) / steps;
            const double t = start + u * length;
            setCrossfader(t, outSide + (inSide - outSide) * u, curve);
            if (settings.style == TransitionStyle::kFilterSweep) {
                setFilter(t, outDeck, -u);        // the outgoing song closes down
                setFilter(t, inDeck, 1.0 - u);    // the incoming song opens up
            }
        }
        if (settings.style == TransitionStyle::kBassSwap) {
            const double half = start + length * 0.5;
            setKill(half, inDeck, DjMixerCore::kEqLow, false);
            setKill(half, outDeck, DjMixerCore::kEqLow, true);
        }

        // The outgoing song is done: pause it, and clean its settings afterwards.
        const double end = start + length;
        add(make(end, EventType::kPause, outDeck));
        neutralize(end + kResetDelaySeconds, outDeck);

        lastTransitionLength = length;
    }

    const size_t last = n - 1;
    plan.trackEnd[last] =
            plan.trackStart[last] + (regions[last].end - startPosition[last]) / plan.trackRate[last];

    // A last song that is cut short fades out and stops, instead of ending in
    // the middle of a note.
    if (regions[last].end < tracks[last].durationSeconds - kEndFadeWorthwhileSeconds) {
        const int deck = static_cast<int>(last % 2);
        const double playedLast = plan.trackEnd[last] - plan.trackStart[last];
        const double fade = std::min(std::max(0.0, settings.endFadeSeconds), 0.5 * playedLast);
        if (fade > 0.0) {
            const int steps = std::max(1, static_cast<int>(std::ceil(fade / kStepSeconds)));
            for (int s = 0; s <= steps; ++s) {
                setDeckGain(plan.trackEnd[last] - fade + fade * s / steps, deck,
                            1.0 - static_cast<double>(s) / steps);
            }
        }
        add(make(plan.trackEnd[last], EventType::kPause, deck));
    }

    plan.totalSeconds = plan.trackEnd[last] + std::max(0.0, settings.tailSeconds);

    std::stable_sort(plan.events.begin(), plan.events.end(),
                     [](const Event &a, const Event &b) { return a.time < b.time; });
    return plan;
}

}  // namespace mix
