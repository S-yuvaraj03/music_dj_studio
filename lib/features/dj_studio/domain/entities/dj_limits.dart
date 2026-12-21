/// Ranges the DJ workspace offers - kept in one place instead of as magic
/// numbers inside widgets. (The native engine accepts a wider speed range
/// as a safety net; these are the ones that make musical sense.)
abstract final class DjLimits {
  /// Speed range: -50% .. +50%, centered on normal speed (1.0).
  static const double minRate = 0.5;
  static const double maxRate = 1.5;

  /// Speed slider steps of 0.5% each - and 1.0 lands exactly on a step, so
  /// "normal speed" is actually hittable.
  static const int rateSliderDivisions = 200;

  /// How long BRAKE takes to stop a deck, and how long BACKSPIN takes to
  /// wind down.
  static const Duration brakeDuration = Duration(milliseconds: 1200);
  static const Duration backspinDuration = Duration(milliseconds: 1000);

  /// Waveform resolution: buckets per second of track. Must match
  /// kWaveformBucketsPerSecond in dj_mixer_core.h.
  static const int waveformBucketsPerSecond = 50;

  /// How much of the track the zoomed waveform shows at once.
  static const double waveformWindowSeconds = 8;
}
