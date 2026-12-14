import 'package:equatable/equatable.dart';

/// A deck's hot cues: [slotCount] slots, each empty (null) or a position in
/// the track.
class HotCues extends Equatable {
  const HotCues([
    this.slots = const <Duration?>[null, null, null, null],
  ]);

  static const int slotCount = 4;

  final List<Duration?> slots;

  Duration? operator [](int slot) => slots[slot];

  /// A copy with [slot] set to [position] (or emptied, when null).
  HotCues withSlot(int slot, Duration? position) {
    final List<Duration?> copy = List<Duration?>.of(slots);
    copy[slot] = position;
    return HotCues(copy);
  }

  @override
  List<Object?> get props => <Object?>[slots];
}
