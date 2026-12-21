import 'dart:typed_data';

/// The shape of a track, for drawing: one (peak, rms) pair per time bucket.
///
/// Deliberately NOT an Equatable: it holds thousands of numbers, and two
/// instances are only ever "the same" when they are the same object (the
/// state reuses the instance), so the default identity comparison is both
/// correct and instant.
class WaveformData {
  WaveformData({required this.values, required this.bucketsPerSecond})
      : maxPeak = _largestPeak(values);

  /// Interleaved [peak0, rms0, peak1, rms1, ...], each 0..1.
  final Float32List values;

  /// How many buckets make up one second of the track.
  final int bucketsPerSecond;

  /// The loudest peak in the track - the drawing scales to it, so a quiet
  /// track is still readable.
  final double maxPeak;

  int get bucketCount => values.length ~/ 2;

  double peakAt(int bucket) => values[2 * bucket];

  double rmsAt(int bucket) => values[2 * bucket + 1];

  static double _largestPeak(Float32List values) {
    double largest = 0;
    for (int i = 0; i < values.length; i += 2) {
      if (values[i] > largest) largest = values[i];
    }
    return largest;
  }
}
