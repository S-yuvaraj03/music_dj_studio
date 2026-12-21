import 'dart:math' as math;

/// The meter's scale. Pure arithmetic, kept apart from the painting so it can
/// be checked on its own.
abstract final class MeterMath {
  /// The bottom of the scale: this level and anything quieter reads as empty.
  static const double floorDb = -60;

  /// The bar turns yellow above this level, and red above [redFromDb].
  static const double yellowFromDb = -12;
  static const double redFromDb = -3;

  /// Linear peak level to meter height, 0..1: -60 dB (and below, and
  /// silence) is 0, 0 dB (and above - clipping) is 1.
  static double levelToFraction(double level) {
    if (!(level > 0)) return 0; // silence, negatives and NaN
    final double db = 20 * math.log(level) / math.ln10;
    if (db <= floorDb) return 0;
    if (db >= 0) return 1;
    return (db - floorDb) / -floorDb;
  }

  /// Where the colour changes, as heights on the bar.
  static double get yellowFraction => (yellowFromDb - floorDb) / -floorDb;

  static double get redFraction => (redFromDb - floorDb) / -floorDb;
}
