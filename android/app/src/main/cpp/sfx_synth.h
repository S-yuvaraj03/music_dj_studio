#pragma once

#include <vector>

/// Synthesized DJ sound effects. Every sound is generated in code, so there
/// are no audio files to bundle or license, and the output is bit-for-bit
/// deterministic - which also makes it testable.
namespace sfx {

// Pad IDs. The order is shared with SfxPad in
// lib/features/dj_studio/domain/entities/sfx_pad.dart - keep both in step.
constexpr int kAirhorn = 0;
constexpr int kAirhornTriple = 1;
constexpr int kSiren = 2;
constexpr int kLaser = 3;
constexpr int kRiser = 4;
constexpr int kBoom = 5;
constexpr int kFall = 6;
constexpr int kClap = 7;
constexpr int kPadCount = 8;

/// Renders pad [pad] as interleaved stereo float at [sampleRate]. Peak level
/// is normalized to 0.8; the first sample is exactly 0 and the last is
/// exactly 0, so a pad never clicks on its own. Returns an empty vector for
/// an unknown pad. Takes tens of milliseconds - never call it from the audio
/// callback.
std::vector<float> synthesizePad(int pad, int sampleRate);

}  // namespace sfx
