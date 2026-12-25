#pragma once

#include <cmath>
#include <limits>
#include <vector>

/// Turns a list of songs into a script for the mixing engine: which deck
/// each song plays on, when each transition starts and how long it lasts,
/// the speed the incoming song needs to match the outgoing one, and the
/// timed crossfader / EQ / filter moves that make the transition.
///
/// Pure logic - no audio, no platform code - so every decision can be
/// checked in the unit tests. The mix renderer runs the script on the same
/// engine that plays live, so an exported mix sounds like a live one.
namespace mix {

enum class TransitionStyle {
    /// Equal-power crossfade.
    kCrossfade,
    /// Both songs full volume in the middle; the incoming song's bass is held
    /// back and swapped in for the outgoing song's bass half way through.
    kBassSwap,
    /// Crossfade while the outgoing song is filtered down to nothing and the
    /// incoming song opens up from a thin, high-passed sound.
    kFilterSweep,
};

struct TrackInfo {
    double durationSeconds = 0.0;
    /// Detected tempo, 0 = unknown (see bpm_detector.h; reported inside a
    /// 75-150 window, so a track can be half or double its felt tempo).
    double bpm = 0.0;
    double bpmConfidence = 0.0;
    /// Time of the first beat from the start of the track.
    double firstBeatSeconds = 0.0;
    /// Integrated loudness in LUFS (song_metrics.h); NaN = not measured.
    double loudnessLufs = std::numeric_limits<double>::quiet_NaN();
    /// Loudest sample, 0..1+ (0 = not measured).
    double samplePeak = 0.0;
    /// The part of the song to use, in seconds from its start. A
    /// trimEndSeconds of 0 (or less) means "to the end". A trim that leaves
    /// less than 4 seconds is ignored.
    double trimStartSeconds = 0.0;
    double trimEndSeconds = 0.0;
};

struct Settings {
    TransitionStyle style = TransitionStyle::kCrossfade;
    /// Wanted transition length; shortened where a track cannot take it.
    double transitionSeconds = 12.0;
    /// Match the incoming song's tempo to the outgoing one and start it on
    /// one of the outgoing song's beats.
    bool beatMatch = true;
    /// Below this detector confidence a tempo counts as unknown.
    double minTempoConfidence = 0.3;
    /// Beat matching is skipped when it would need a speed change bigger
    /// than this (0.12 = 12%).
    double maxRateChange = 0.12;
    /// A transition finishes this long before the outgoing song ends.
    double outroSeconds = 2.0;
    /// Silence appended after the last song.
    double tailSeconds = 1.0;

    /// Level the songs: each gets a fixed gain that brings it to
    /// [targetLufs], within the limits below.
    bool normalizeLoudness = true;
    double targetLufs = -16.0;
    double maxBoostDb = 12.0;
    double maxCutDb = 24.0;
    /// A boosted song's loudest sample may not pass this (so levelling never
    /// clips a peaky song).
    double peakCeiling = 0.97;

    /// A first song that starts part-way in fades in over this long; a last
    /// song that is cut short fades out over this long.
    double startFadeSeconds = 1.0;
    double endFadeSeconds = 3.0;
};

enum class EventType {
    kLoad,           // load track onto deck and START playing it at startPosition
    kPause,          // pause deck
    kSetGain,        // deck volume 0..1 in value
    kSetRate,        // deck speed in value
    kSetCrossfader,  // position (0 = deck A .. 1 = deck B) in value, curve in curve
    kSetEqGain,      // deck, band, value in dB
    kSetEqKill,      // deck, band, flag
    kSetFilter,      // deck, value -1..+1
    kSetTrim,        // deck, linear gain in value (levelling)
};

struct Event {
    double time = 0.0;  // seconds on the mix timeline
    EventType type = EventType::kPause;
    int deck = 0;
    int track = 0;            // kLoad: index into the track list
    int band = 0;             // kSetEqGain / kSetEqKill
    int curve = 0;            // kSetCrossfader
    double value = 0.0;
    double startPosition = 0.0;  // kLoad: where in the track playback starts
    bool flag = false;
};

struct TransitionInfo {
    int fromTrack = 0;
    int toTrack = 0;
    double start = 0.0;   // timeline seconds
    double length = 0.0;
    /// Speed the incoming song plays at (1.0 = unchanged).
    double incomingRate = 1.0;
    /// Where the incoming song starts, in its own time.
    double incomingStartPosition = 0.0;
    /// True when the incoming song was tempo-matched AND started on a beat
    /// of the outgoing song.
    bool beatMatched = false;
    /// 1 = beat for beat, 2 = the incoming beats are twice as fast as the
    /// outgoing ones, 0.5 = half as fast (octave-confused tempo detection).
    double octave = 1.0;
};

struct Plan {
    std::vector<Event> events;  // sorted by time; equal times keep their order
    std::vector<TransitionInfo> transitions;
    std::vector<double> trackStart;  // timeline second each song starts playing
    std::vector<double> trackEnd;    // ... and finishes
    std::vector<double> trackRate;
    std::vector<double> trackTrim;         // the levelling gain of each song
    std::vector<double> trackRegionStart;  // the part of each song that is used
    std::vector<double> trackRegionEnd;
    double totalSeconds = 0.0;
};

/// Plans a mix of [tracks] in the given order, alternating decks A and B.
/// Returns an empty plan if there are no tracks or any duration is not
/// positive.
Plan planMix(const std::vector<TrackInfo> &tracks, const Settings &settings);

}  // namespace mix
