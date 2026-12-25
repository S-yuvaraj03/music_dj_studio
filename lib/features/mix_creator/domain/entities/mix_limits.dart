/// The limits of a mix, in one place.
abstract final class MixLimits {
  static const int minSongs = 2;
  static const int maxSongs = 5;
  static const double minTransitionSeconds = 4;
  static const double maxTransitionSeconds = 30;
  static const double defaultTransitionSeconds = 12;

  /// The shortest part of a song a trim may leave.
  static const double minPartSeconds = 10;
}
