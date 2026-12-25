import 'package:equatable/equatable.dart';

import '../../../library/domain/entities/track.dart';
import '../../domain/entities/crossfader_curve.dart';
import '../../domain/entities/deck_effect.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/deck_page.dart';
import '../../domain/entities/dj_deck_state.dart';
import '../../domain/entities/eq_band.dart';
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

/// An EQ knob moved; [position] 0..1 (0.5 = flat).
final class DjEqChanged extends DjStudioEvent {
  const DjEqChanged({
    required this.deck,
    required this.band,
    required this.position,
  });

  final DeckId deck;
  final EqBand band;
  final double position;

  @override
  List<Object?> get props => <Object?>[deck, band, position];
}

/// Toggle the kill switch of one EQ band.
final class DjEqKillToggled extends DjStudioEvent {
  const DjEqKillToggled({required this.deck, required this.band});

  final DeckId deck;
  final EqBand band;

  @override
  List<Object?> get props => <Object?>[deck, band];
}

/// The sweep filter moved; [value] -1 (low-pass) .. 0 (off) .. +1 (high-pass).
final class DjFilterChanged extends DjStudioEvent {
  const DjFilterChanged({required this.deck, required this.value});

  final DeckId deck;
  final double value;

  @override
  List<Object?> get props => <Object?>[deck, value];
}

/// Eject: the user took the song off a deck.
final class DjDeckEjected extends DjStudioEvent {
  const DjDeckEjected(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// Quantize switched on or off for a deck.
final class DjQuantizeToggled extends DjStudioEvent {
  const DjQuantizeToggled({required this.deck});

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// The user changed a deck's effect (type, on/off, amount or its setting).
final class DjEffectChanged extends DjStudioEvent {
  const DjEffectChanged({required this.deck, required this.settings});

  final DeckId deck;
  final DeckEffectSettings settings;

  @override
  List<Object?> get props => <Object?>[deck, settings];
}

/// Switch [deck]'s lower area to [page] (selecting the page that is already
/// showing goes back to the transport controls).
final class DjDeckPageSelected extends DjStudioEvent {
  const DjDeckPageSelected({required this.deck, required this.page});

  final DeckId deck;
  final DeckPage page;

  @override
  List<Object?> get props => <Object?>[deck, page];
}

/// A hot cue pad was pressed (fired on finger-down): sets an empty cue at
/// the playhead, jumps to a set one, or clears it in clear mode.
final class DjCuePressed extends DjStudioEvent {
  const DjCuePressed({required this.deck, required this.slot});

  final DeckId deck;
  final int slot;

  @override
  List<Object?> get props => <Object?>[deck, slot];
}

final class DjCueClearModeToggled extends DjStudioEvent {
  const DjCueClearModeToggled(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// Loop [beats] beats from the playhead (pressing the loop that is already
/// running leaves it). Needs a tempo.
final class DjLoopRequested extends DjStudioEvent {
  const DjLoopRequested({required this.deck, required this.beats});

  final DeckId deck;
  final double beats;

  @override
  List<Object?> get props => <Object?>[deck, beats];
}

final class DjLoopExited extends DjStudioEvent {
  const DjLoopExited(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
}

/// Switch [deck]'s waveform between the whole track and the zoomed,
/// scrolling view.
final class DjWaveformZoomToggled extends DjStudioEvent {
  const DjWaveformZoomToggled(this.deck);

  final DeckId deck;

  @override
  List<Object?> get props => <Object?>[deck];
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
