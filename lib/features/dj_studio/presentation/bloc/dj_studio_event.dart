import 'package:equatable/equatable.dart';

import '../../../library/domain/entities/track.dart';
import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/dj_deck_state.dart';
import '../../domain/entities/sfx_pad.dart';

sealed class DjStudioEvent extends Equatable {
  const DjStudioEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// The workspace opened: subscribe to the engine and the main player,
/// bring the engine in line with the screen, load the library.
final class DjStudioStarted extends DjStudioEvent {
  const DjStudioStarted();
}

final class DjTrackLoadRequested extends DjStudioEvent {
  const DjTrackLoadRequested({required this.deck, required this.track});

  final DeckId deck;
  final Track track;

  @override
  List<Object?> get props => <Object?>[deck, track];
}

final class DjPlayPauseToggled extends DjStudioEvent {
  const DjPlayPauseToggled(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

final class DjSeekRequested extends DjStudioEvent {
  const DjSeekRequested({required this.deck, required this.position});

  final DeckId deck;
  final Duration position;

  @override
  List<Object?> get props => <Object?>[deck, position];
}

final class DjDeckGainChanged extends DjStudioEvent {
  const DjDeckGainChanged({required this.deck, required this.gain});

  final DeckId deck;
  final double gain;

  @override
  List<Object?> get props => <Object?>[deck, gain];
}

final class DjDeckRateChanged extends DjStudioEvent {
  const DjDeckRateChanged({required this.deck, required this.rate});

  final DeckId deck;
  final double rate;

  @override
  List<Object?> get props => <Object?>[deck, rate];
}

final class DjCrossfaderMoved extends DjStudioEvent {
  const DjCrossfaderMoved(this.position);

  final double position;

  @override
  List<Object?> get props => <Object?>[position];
}

final class DjCrossfaderCurveChanged extends DjStudioEvent {
  const DjCrossfaderCurveChanged(this.curve);

  final CrossfaderCurve curve;

  @override
  List<Object?> get props => <Object?>[curve];
}

/// The screen showed the current failure - clear it, so the same failure
/// can be shown again next time.
final class DjFailureAcknowledged extends DjStudioEvent {
  const DjFailureAcknowledged();
}

/// The user corrected the detected tempo by an octave: [shift] +1 = double
/// (x2), -1 = half.
final class DjBpmOctaveShifted extends DjStudioEvent {
  const DjBpmOctaveShifted({required this.deck, required this.shift});

  final DeckId deck;
  final int shift;

  @override
  List<Object?> get props => <Object?>[deck, shift];
}

/// Match [deck]'s speed to the other deck's current tempo.
final class DjSyncRequested extends DjStudioEvent {
  const DjSyncRequested(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// Toggle backwards playback on [deck].
final class DjReverseToggled extends DjStudioEvent {
  const DjReverseToggled(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// Turntable-style stop of [deck].
final class DjBrakeRequested extends DjStudioEvent {
  const DjBrakeRequested(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// Fast rewind of [deck], then back to normal play.
final class DjBackspinRequested extends DjStudioEvent {
  const DjBackspinRequested(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// A sound-effect pad was pressed (fired on finger-down).
final class DjSfxPadPressed extends DjStudioEvent {
  const DjSfxPadPressed(this.pad);

  final SfxPad pad;

  @override
  List<Object?> get props => <Object?>[pad];
}

/// Fade out every playing sound effect.
final class DjSfxStopRequested extends DjStudioEvent {
  const DjSfxStopRequested();
}

final class DjSfxVolumeChanged extends DjStudioEvent {
  const DjSfxVolumeChanged(this.volume);

  final double volume;

  @override
  List<Object?> get props => <Object?>[volume];
}

// ---- Dispatched by the bloc itself, from its stream subscriptions. ----

final class DjDeckStatesReceived extends DjStudioEvent {
  const DjDeckStatesReceived(this.states);

  final List<DjDeckState> states;

  @override
  List<Object?> get props => <Object?>[states];
}

final class DjMainPlayerStarted extends DjStudioEvent {
  const DjMainPlayerStarted();
}

final class DjEngineStreamFailed extends DjStudioEvent {
  const DjEngineStreamFailed(this.error);

  final Object error;

  @override
  List<Object?> get props => <Object?>[error];
}
