import 'package:equatable/equatable.dart';

import 'deck_id.dart';

/// Peak level of one stereo signal, linear: 0 is silence, 1.0 is full scale.
class StereoLevel extends Equatable {
  const StereoLevel(this.left, this.right);

  static const StereoLevel silent = StereoLevel(0, 0);

  final double left;
  final double right;

  @override
  List<Object?> get props => <Object?>[left, right];
}

/// What the level meters show, pushed by the native engine about 30 times a
/// second.
class DjLevels extends Equatable {
  const DjLevels({
    this.deckA = StereoLevel.silent,
    this.deckB = StereoLevel.silent,
    this.master = StereoLevel.silent,
    this.isClipping = false,
  });

  const DjLevels.silent() : this();

  /// What each deck contributes to the mix: measured after its EQ, filter,
  /// volume and the crossfader.
  final StereoLevel deckA;
  final StereoLevel deckB;

  /// The mix, measured BEFORE the engine's safety limiter - so it can read
  /// above 1.0, which is clipping.
  final StereoLevel master;

  /// Lit for about a second after the master last went above 1.0.
  final bool isClipping;

  StereoLevel deck(DeckId id) => switch (id) {
        DeckId.a => deckA,
        DeckId.b => deckB,
      };

  @override
  List<Object?> get props => <Object?>[deckA, deckB, master, isClipping];
}
