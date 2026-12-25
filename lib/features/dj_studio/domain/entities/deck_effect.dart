import 'package:equatable/equatable.dart';

/// The deck's send effect. The ORDER must match the native side (Type in
/// dj_effects.h): the index is what crosses the platform channel.
enum DeckEffectType {
  echo('Echo'),
  reverb('Reverb'),
  flanger('Flanger');

  const DeckEffectType(this.label);

  final String label;
}

/// How long one echo is, in beats of the deck's tempo.
enum EchoBeats {
  quarter(0.25, '1/4'),
  half(0.5, '1/2'),
  threeQuarters(0.75, '3/4'),
  one(1, '1');

  const EchoBeats(this.beats, this.label);

  final double beats;
  final String label;
}

enum RoomSize {
  small(0.2, 'Small'),
  medium(0.55, 'Medium'),
  large(0.9, 'Large');

  const RoomSize(this.size, this.label);

  /// 0 (small) .. 1 (large), as the native reverb takes it.
  final double size;
  final String label;
}

enum FlangerSpeed {
  slow(10, 'Slow'),
  medium(4, 'Medium'),
  fast(1.5, 'Fast');

  const FlangerSpeed(this.seconds, this.label);

  /// Seconds for one sweep.
  final double seconds;
  final String label;
}

/// What the user set on a deck's effect.
class DeckEffectSettings extends Equatable {
  const DeckEffectSettings({
    this.type = DeckEffectType.echo,
    this.enabled = false,
    this.amount = 0.5,
    this.echoBeats = EchoBeats.half,
    this.room = RoomSize.medium,
    this.flangerSpeed = FlangerSpeed.medium,
  });

  /// The tempo an echo is timed to when the deck's tempo is unknown.
  static const double assumedBpm = 120;
  static const double minEchoSeconds = 0.02;
  static const double maxEchoSeconds = 2;

  final DeckEffectType type;
  final bool enabled;

  /// 0..1: how much effect is heard (for the echo, also how many repeats).
  final double amount;
  final EchoBeats echoBeats;
  final RoomSize room;
  final FlangerSpeed flangerSpeed;

  /// The number the native effect takes for this setting: the echo time in
  /// seconds (so it falls on the beat at the deck's CURRENT tempo, [bpm] -
  /// speed setting included), the reverb's room size, or the flanger's
  /// seconds per sweep.
  double nativeParam({double? bpm}) {
    final double tempo = (bpm != null && bpm > 0) ? bpm : assumedBpm;
    return switch (type) {
      DeckEffectType.echo => (echoBeats.beats * 60 / tempo)
          .clamp(minEchoSeconds, maxEchoSeconds)
          .toDouble(),
      DeckEffectType.reverb => room.size,
      DeckEffectType.flanger => flangerSpeed.seconds,
    };
  }

  DeckEffectSettings copyWith({
    DeckEffectType? type,
    bool? enabled,
    double? amount,
    EchoBeats? echoBeats,
    RoomSize? room,
    FlangerSpeed? flangerSpeed,
  }) {
    return DeckEffectSettings(
      type: type ?? this.type,
      enabled: enabled ?? this.enabled,
      amount: amount ?? this.amount,
      echoBeats: echoBeats ?? this.echoBeats,
      room: room ?? this.room,
      flangerSpeed: flangerSpeed ?? this.flangerSpeed,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[type, enabled, amount, echoBeats, room, flangerSpeed];
}
