/// Pure arithmetic for the waveform view: which buckets a pixel column
/// covers, and where the beat lines fall. Kept apart from the painting so
/// it can be checked on its own (the invariants are noted on each function).
abstract final class WaveformGeometry {
  /// Overview mode: a track of [bucketCount] buckets spread across [width]
  /// pixel columns. Returns the half-open bucket range [start, end) that
  /// column [x] covers. For any 0 <= x < width and bucketCount >= 1:
  /// 0 <= start < end <= bucketCount.
  static ({int start, int end}) overviewRange(int x, int width, int bucketCount) {
    final int first = (x * bucketCount) ~/ width;
    final int start = first >= bucketCount ? bucketCount - 1 : first;
    int end = ((x + 1) * bucketCount) ~/ width;
    if (end <= start) end = start + 1;
    if (end > bucketCount) end = bucketCount;
    return (start: start, end: end);
  }

  /// Zoomed mode: a window starting at [windowStart] seconds and lasting
  /// [windowSeconds] across [width] pixel columns. Returns the half-open
  /// bucket range for column [x], or null when that column lies outside the
  /// track (before its start or past its end). When not null:
  /// 0 <= start < end <= bucketCount.
  static ({int start, int end})? zoomedRange(
    int x,
    int width,
    double windowStart,
    double windowSeconds,
    int bucketsPerSecond,
    int bucketCount,
  ) {
    final double t0 = windowStart + x / width * windowSeconds;
    final double t1 = windowStart + (x + 1) / width * windowSeconds;
    int start = (t0 * bucketsPerSecond).floor();
    int end = (t1 * bucketsPerSecond).floor() + 1;
    if (end <= 0 || start >= bucketCount) return null;
    if (start < 0) start = 0;
    if (end > bucketCount) end = bucketCount;
    if (end <= start) end = start + 1;
    return (start: start, end: end);
  }

  /// The beat times (seconds) that fall inside [from, to], on a grid of
  /// beats [period] seconds apart with one at [firstBeat]. At most
  /// [maxBeats] are returned, so a tiny period cannot run away.
  static List<double> beatTimes(
    double firstBeat,
    double period,
    double from,
    double to, {
    int maxBeats = 64,
  }) {
    if (period <= 0 || to < from) return const <double>[];
    final List<double> beats = <double>[];
    int k = ((from - firstBeat) / period).ceil();
    while (beats.length < maxBeats) {
      final double t = firstBeat + k * period;
      if (t > to) break;
      beats.add(t);
      ++k;
    }
    return beats;
  }
}
