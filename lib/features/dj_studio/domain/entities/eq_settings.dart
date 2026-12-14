import 'package:equatable/equatable.dart';

import 'eq_band.dart';

/// The knob law shared by the screen and the engine.
abstract final class EqMath {
  static const double minDb = -26;
  static const double maxDb = 6;

  /// Knob position 0..1 to decibels: the middle (0.5) is exactly flat,
  /// the bottom is -26 dB, the top is +6 dB. (Killing a band is a separate
  /// switch, not the bottom of the knob.)
  static double positionToDb(double position) {
    final double p = position < 0 ? 0 : (position > 1 ? 1 : position);
    return p < 0.5 ? minDb * (1 - p / 0.5) : maxDb * (p - 0.5) / 0.5;
  }
}

/// One deck's EQ as the user set it: a knob position per band (0.5 = flat)
/// and a kill switch per band.
class EqSettings extends Equatable {
  const EqSettings({
    this.low = 0.5,
    this.mid = 0.5,
    this.high = 0.5,
    this.killLow = false,
    this.killMid = false,
    this.killHigh = false,
  });

  final double low;
  final double mid;
  final double high;
  final bool killLow;
  final bool killMid;
  final bool killHigh;

  double position(EqBand band) => switch (band) {
        EqBand.low => low,
        EqBand.mid => mid,
        EqBand.high => high,
      };

  bool isKilled(EqBand band) => switch (band) {
        EqBand.low => killLow,
        EqBand.mid => killMid,
        EqBand.high => killHigh,
      };

  EqSettings withPosition(EqBand band, double position) => switch (band) {
        EqBand.low => copyWith(low: position),
        EqBand.mid => copyWith(mid: position),
        EqBand.high => copyWith(high: position),
      };

  EqSettings withKill(EqBand band, bool kill) => switch (band) {
        EqBand.low => copyWith(killLow: kill),
        EqBand.mid => copyWith(killMid: kill),
        EqBand.high => copyWith(killHigh: kill),
      };

  EqSettings copyWith({
    double? low,
    double? mid,
    double? high,
    bool? killLow,
    bool? killMid,
    bool? killHigh,
  }) {
    return EqSettings(
      low: low ?? this.low,
      mid: mid ?? this.mid,
      high: high ?? this.high,
      killLow: killLow ?? this.killLow,
      killMid: killMid ?? this.killMid,
      killHigh: killHigh ?? this.killHigh,
    );
  }

  @override
  List<Object?> get props => <Object?>[low, mid, high, killLow, killMid, killHigh];
}
