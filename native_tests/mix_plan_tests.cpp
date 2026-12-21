// Tests for planMix: the decisions behind an automatic mix.
#include "mix_plan.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

#include "dj_mixer_core.h"

using namespace mix;

static int g_failures = 0;
#define CHECK(cond, msg)                                       \
    do {                                                       \
        if (cond) { std::printf("ok:   %s\n", msg); }          \
        else { std::printf("FAIL: %s\n", msg); ++g_failures; } \
    } while (0)

namespace {
char g_msg[220];
const char *fmt(const char *f, double a = 0, double b = 0, double c = 0) { std::snprintf(g_msg, sizeof g_msg, f, a, b, c); return g_msg; }

TrackInfo track(double duration, double bpm = 0.0, double firstBeat = 0.0, double confidence = 0.9) {
    TrackInfo t;
    t.durationSeconds = duration;
    t.bpm = bpm;
    t.bpmConfidence = confidence;
    t.firstBeatSeconds = firstBeat;
    return t;
}

std::vector<Event> eventsOf(const Plan &p, EventType type, int deck = -1) {
    std::vector<Event> out;
    for (const Event &e : p.events)
        if (e.type == type && (deck < 0 || e.deck == deck)) out.push_back(e);
    return out;
}

bool sortedByTime(const Plan &p) {
    for (size_t i = 1; i < p.events.size(); ++i)
        if (p.events[i].time < p.events[i - 1].time) return false;
    return true;
}

bool sameEvents(const Plan &a, const Plan &b) {
    if (a.events.size() != b.events.size()) return false;
    for (size_t i = 0; i < a.events.size(); ++i) {
        const Event &x = a.events[i], &y = b.events[i];
        if (x.time != y.time || x.type != y.type || x.deck != y.deck || x.track != y.track || x.band != y.band ||
            x.curve != y.curve || x.value != y.value || x.startPosition != y.startPosition || x.flag != y.flag)
            return false;
    }
    return true;
}
}  // namespace

int main() {
    std::printf("=== basics ===\n");
    {
        CHECK(planMix({}, Settings()).events.empty(), "no songs -> an empty plan");
        CHECK(planMix({track(100), track(0)}, Settings()).events.empty(), "a song with no length -> an empty plan (nothing is guessed)");
        const Plan p = planMix({track(180)}, Settings());
        const auto loads = eventsOf(p, EventType::kLoad);
        CHECK(loads.size() == 1 && loads[0].time == 0.0 && loads[0].deck == 0 && loads[0].track == 0 && p.transitions.empty(),
              "one song: loaded on deck A at 0:00, no transition");
        CHECK(std::fabs(p.totalSeconds - 181.0) < 1e-9, "...and the mix lasts the song plus the 1 s tail");
    }

    std::printf("\n=== two songs, no tempo information ===\n");
    {
        Settings s;
        s.transitionSeconds = 12;
        const Plan p = planMix({track(200), track(180)}, s);
        const TransitionInfo &t = p.transitions[0];
        CHECK(p.transitions.size() == 1 && std::fabs(t.start - (200 - 12 - 2)) < 1e-9 && std::fabs(t.length - 12) < 1e-9,
              fmt("the transition runs 12 s and ends 2 s before the first song does (starts at %.1f s)", t.start));
        const auto loads = eventsOf(p, EventType::kLoad);
        CHECK(loads.size() == 2 && loads[1].deck == 1 && loads[1].track == 1 && loads[1].time == t.start && loads[1].startPosition == 0.0 && t.incomingRate == 1.0 && !t.beatMatched,
              "the second song starts on deck B at the transition, from its beginning, at normal speed");
        CHECK(sortedByTime(p), "events are in time order");
        const auto xf = eventsOf(p, EventType::kSetCrossfader);
        bool rising = true;
        for (size_t i = 1; i < xf.size(); ++i) if (xf[i].value < xf[i - 1].value - 1e-12) rising = false;
        CHECK(xf.front().value == 0.0 && std::fabs(xf.back().value - 1.0) < 1e-12 && rising, "the crossfader goes from deck A's side to deck B's, never back");
        const auto pause = eventsOf(p, EventType::kPause, 0);
        CHECK(pause.size() == 1 && std::fabs(pause[0].time - (t.start + t.length)) < 1e-9, "deck A is paused the moment the transition ends");
        const auto resets = eventsOf(p, EventType::kSetFilter, 0);
        CHECK(!resets.empty() && resets.back().value == 0.0 && resets.back().time > pause[0].time, "...and its EQ and filter are put back to neutral afterwards");
        CHECK(std::fabs(p.totalSeconds - (t.start + (180.0 / 1.0) + 1.0)) < 1e-9, "the mix ends when the second song does (plus the tail)");
    }

    std::printf("\n=== tempo matching ===\n");
    {
        Settings s;
        s.transitionSeconds = 16;
        const Plan p = planMix({track(200, 120, 0.10), track(200, 124, 0.37)}, s);
        const TransitionInfo &t = p.transitions[0];
        CHECK(t.beatMatched && std::fabs(t.incomingRate - 120.0 / 124.0) < 1e-12 && t.octave == 1.0 && std::fabs(t.incomingStartPosition - 0.37) < 1e-12,
              fmt("120 -> 124 BPM: the incoming song is slowed to %.4f and starts on its first beat", t.incomingRate));
        // beat grids: outgoing beat k at 0.10 + 0.5 k ; incoming beat m at start + m * period_in / rate
        double worst = 0;
        for (int m = 0; m < 40; ++m) {
            const double incoming = t.start + m * (60.0 / 124.0) / t.incomingRate;
            const double k = std::round((incoming - 0.10) / 0.5);
            worst = std::fmax(worst, std::fabs(incoming - (0.10 + 0.5 * k)));
        }
        CHECK(worst < 1e-9, fmt("every one of the first 40 incoming beats lands on an outgoing beat (worst miss %.2e s)", worst));
    }
    {
        Settings s;
        const Plan p = planMix({track(200, 76, 0.20), track(200, 150, 0.05)}, s);
        const TransitionInfo &t = p.transitions[0];
        CHECK(t.beatMatched && t.octave == 2.0 && std::fabs(t.incomingRate - 76.0 * 2 / 150.0) < 1e-12,
              fmt("76 -> 150 BPM (an octave apart): matched double-time, speed %.4f", t.incomingRate));
        double worst = 0;
        for (int m = 0; m < 40; m += 2) {  // every second incoming beat is an outgoing beat
            const double incoming = t.start + m * (60.0 / 150.0) / t.incomingRate;
            const double k = std::round((incoming - 0.20) / (60.0 / 76.0));
            worst = std::fmax(worst, std::fabs(incoming - (0.20 + (60.0 / 76.0) * k)));
        }
        CHECK(worst < 1e-9, "...and every second incoming beat lands on an outgoing beat");
        const Plan q = planMix({track(200, 150, 0.05), track(200, 76, 0.20)}, s);
        CHECK(q.transitions[0].octave == 0.5 && std::fabs(q.transitions[0].incomingRate - 150.0 * 0.5 / 76.0) < 1e-12, "150 -> 76 BPM: matched half-time");
    }
    {
        Settings s;
        const Plan far = planMix({track(200, 100, 0), track(200, 140, 0)}, s);
        CHECK(!far.transitions[0].beatMatched && far.transitions[0].incomingRate == 1.0 && far.transitions[0].incomingStartPosition == 0.0,
              "100 -> 140 BPM needs a 30%+ speed change: not matched, the song plays at normal speed");
        const Plan unsure = planMix({track(200, 120, 0, 0.1), track(200, 124, 0, 0.9)}, s);
        CHECK(!unsure.transitions[0].beatMatched, "a tempo the detector was not confident about is not trusted");
        s.beatMatch = false;
        const Plan off = planMix({track(200, 120, 0), track(200, 124, 0)}, s);
        CHECK(!off.transitions[0].beatMatched && off.transitions[0].incomingRate == 1.0, "with beat matching off, nothing is matched");
    }

    std::printf("\n=== transitions that must fit ===\n");
    {
        Settings s;
        s.transitionSeconds = 30;
        const Plan p = planMix({track(20), track(200)}, s);
        CHECK(p.transitions[0].length <= 0.45 * 20 + 1e-9 && p.transitions[0].length >= 2.0, fmt("a 20 s song cannot take a 30 s transition: shortened to %.1f s", p.transitions[0].length));
        bool fits = true;
        const Plan short_ = planMix({track(6), track(6), track(6)}, s);
        for (size_t i = 0; i < short_.transitions.size(); ++i) {
            const TransitionInfo &t = short_.transitions[i];
            if (t.start < short_.trackStart[i] - 1e-9 || t.length < 0.2 - 1e-12 || t.start + t.length > short_.trackEnd[i] + 1e-9) fits = false;
        }
        CHECK(fits && sortedByTime(short_), "three 6 s songs: every transition starts after its song does and ends before it ends");
    }

    std::printf("\n=== five songs ===\n");
    {
        Settings s;
        s.transitionSeconds = 10;
        std::vector<TrackInfo> five = {track(150, 120, 0.1), track(180, 122, 0.3), track(170, 118, 0.2), track(160, 124, 0.0), track(200, 121, 0.4)};
        const Plan p = planMix(five, s);
        const auto loads = eventsOf(p, EventType::kLoad);
        bool decks = loads.size() == 5, afterPause = true, noOverlap = true, increasing = true;
        for (size_t i = 0; i < loads.size() && decks; ++i) if (loads[i].deck != static_cast<int>(i % 2) || loads[i].track != static_cast<int>(i)) decks = false;
        for (size_t i = 2; i < loads.size(); ++i) {
            bool found = false;
            for (const Event &e : eventsOf(p, EventType::kPause, loads[i].deck)) if (e.time <= loads[i].time + 1e-9) found = true;
            if (!found) afterPause = false;
        }
        for (size_t i = 1; i < p.transitions.size(); ++i)
            if (p.transitions[i].start < p.transitions[i - 1].start + p.transitions[i - 1].length + 1.0 - 1e-9) noOverlap = false;
        for (size_t i = 1; i < p.trackStart.size(); ++i) if (p.trackStart[i] <= p.trackStart[i - 1]) increasing = false;
        CHECK(decks, "five songs alternate decks A, B, A, B, A, in order");
        CHECK(afterPause, "a deck is only reloaded after the song it was playing has been paused");
        CHECK(noOverlap, "transitions never overlap, and each song plays alone for at least a second between them");
        CHECK(increasing && sortedByTime(p), "song start times increase and events are in order");
        bool inRange = true;
        for (const Event &e : p.events) if (e.time < 0 || e.time > p.totalSeconds) inRange = false;
        CHECK(inRange && std::fabs(p.totalSeconds - (p.trackEnd[4] + 1.0)) < 1e-9, fmt("every event is inside the mix, which lasts %.1f s", p.totalSeconds));
        std::size_t matched = 0;
        for (const TransitionInfo &t : p.transitions) if (t.beatMatched) ++matched;
        CHECK(matched == 4, "all four transitions between similar tempos are beat-matched");
        CHECK(sameEvents(p, planMix(five, s)), "deterministic: the same input gives the same plan");
    }

    std::printf("\n=== transition styles ===\n");
    {
        Settings s;
        s.style = TransitionStyle::kBassSwap;
        s.transitionSeconds = 16;
        const Plan p = planMix({track(200), track(200)}, s);
        const TransitionInfo &t = p.transitions[0];
        bool fullCenter = true;
        for (const Event &e : eventsOf(p, EventType::kSetCrossfader)) if (e.curve != DjMixerCore::kCurveFullCenter) fullCenter = false;
        bool killAtStart = false, swap = false;
        for (const Event &e : eventsOf(p, EventType::kSetEqKill)) {
            if (e.deck == 1 && e.band == DjMixerCore::kEqLow && e.flag && e.time == t.start) killAtStart = true;
            if (std::fabs(e.time - (t.start + t.length / 2)) < 1e-9 && e.deck == 1 && !e.flag) swap = true;
        }
        bool outKilled = false;
        for (const Event &e : eventsOf(p, EventType::kSetEqKill, 0)) if (e.flag && std::fabs(e.time - (t.start + t.length / 2)) < 1e-9) outKilled = true;
        CHECK(fullCenter && killAtStart && swap && outKilled, "bass swap: the incoming bass starts killed, and at the half-way point swaps with the outgoing bass; both songs stay at full volume");
    }
    {
        Settings s;
        s.style = TransitionStyle::kFilterSweep;
        s.transitionSeconds = 16;
        const Plan p = planMix({track(200), track(200)}, s);
        const TransitionInfo &t = p.transitions[0];
        double outMin = 0, inMax = -2, inAtStart = 9;
        bool inRange = true;
        for (const Event &e : eventsOf(p, EventType::kSetFilter)) {
            if (e.value < -1 - 1e-12 || e.value > 1 + 1e-12) inRange = false;
            if (e.time > t.start + t.length + 0.01) continue;
            if (e.deck == 0) outMin = std::fmin(outMin, e.value);
            if (e.deck == 1) { inMax = std::fmax(inMax, e.value); if (e.time == t.start && inAtStart == 9) inAtStart = e.value; }
        }
        CHECK(inRange && std::fabs(outMin + 1.0) < 1e-9 && std::fabs(inMax - 1.0) < 1e-9 && std::fabs(inAtStart - 1.0) < 1e-9,
              "filter sweep: the outgoing song closes down to -1, the incoming opens from +1, always within -1..+1");
    }
    {
        const Plan p = planMix({track(200), track(200)}, Settings());
        bool onlyNeutral = true;
        for (const Event &e : p.events)
            if ((e.type == EventType::kSetFilter || e.type == EventType::kSetEqGain) && e.value != 0.0) onlyNeutral = false;
            else if (e.type == EventType::kSetEqKill && e.flag) onlyNeutral = false;
        CHECK(onlyNeutral, "a plain crossfade touches no EQ or filter (apart from putting them back to neutral)");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
