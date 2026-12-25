import 'mix_settings.dart';
import 'mix_song.dart';

/// A rough idea of how long a mix will be and how big its file. Only a
/// guide: beat matching changes song speeds slightly, short songs get
/// shorter transitions, and the silence the app cuts automatically is not
/// known until the songs are analysed.
class MixEstimate {
  const MixEstimate({required this.duration, required this.fileBytes});

  /// 16-bit stereo at 48 kHz.
  static const int bytesPerSecond = 48000 * 2 * 2;

  /// A transition finishes this long before the song it leaves ends, and the
  /// mix has a short silent tail - the planner's defaults (mix_plan.h).
  static const double outroSeconds = 2;
  static const double tailSeconds = 1;

  final Duration duration;
  final int fileBytes;

  factory MixEstimate.of(List<MixSong> songs, MixSettings settings) {
    double seconds = 0;
    for (final MixSong song in songs) {
      seconds += song.playedSeconds;
    }
    if (songs.length > 1) {
      // The next song starts a transition-length (plus the outro) before the
      // one it follows ends, so each transition saves that much.
      seconds -= (songs.length - 1) * (settings.transitionSeconds + outroSeconds);
    }
    seconds += tailSeconds;
    if (seconds < 0) seconds = 0;
    return MixEstimate(
      duration: Duration(milliseconds: (seconds * 1000).round()),
      fileBytes: (seconds * bytesPerSecond).round(),
    );
  }
}
