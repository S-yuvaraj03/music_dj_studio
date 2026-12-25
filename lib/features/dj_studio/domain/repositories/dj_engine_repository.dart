import '../../../../core/error/result.dart';
import '../../../library/domain/entities/track.dart';
import '../entities/crossfader_curve.dart';
import '../entities/deck_effect.dart';
import '../entities/deck_id.dart';
import '../entities/dj_deck_state.dart';
import '../entities/dj_levels.dart';
import '../entities/eq_band.dart';
import '../entities/sfx_pad.dart';
import '../entities/track_analysis.dart';

/// Everything the DJ workspace asks of the native audio engine. The
/// implementation wraps the Oboe/C++ engine behind Method Channels.
abstract interface class DjEngineRepository {
  /// Live position / duration / play state of both decks, pushed by the
  /// engine (about 10x a second, and only when something changed).
  Stream<List<DjDeckState>> get deckStates;

  /// The level meters' readings, about 30 times a second while someone
  /// listens.
  Stream<DjLevels> get levels;

  /// Decodes [track] and starts playing it on [deck]; returns its tempo
  /// analysis.
  Future<Result<TrackAnalysis>> loadTrack(DeckId deck, Track track);

  Future<Result<void>> play(DeckId deck);
  Future<Result<void>> pause(DeckId deck);

  /// Click-free while audible; never changes play/pause.
  Future<Result<void>> seek(DeckId deck, Duration position);

  /// Per-deck channel volume, 0.0 to 1.0 (multiplied with the crossfader).
  Future<Result<void>> setChannelGain(DeckId deck, double gain);

  /// Playback rate, 1.0 = normal. Speed and pitch move together.
  Future<Result<void>> setRate(DeckId deck, double rate);

  /// Plays [deck] backwards (true) or forwards (false). While playing, the
  /// speed glides through zero instead of flipping.
  Future<Result<void>> setReverse(DeckId deck, bool reversed);

  /// Turntable-style stop over [duration], then the deck pauses.
  Future<Result<void>> brake(DeckId deck, Duration duration);

  /// Fast rewind winding down over [duration], then normal play resumes.
  Future<Result<void>> backspin(DeckId deck, Duration duration);

  /// Opens the audio output and synthesizes the sound-effect pads. Call once
  /// when the workspace opens; pads are silent until it succeeds.
  Future<Result<void>> prepareSfx();

  /// Plays [pad] on top of the music (not affected by the crossfader).
  Future<Result<void>> triggerSfxPad(SfxPad pad);

  /// Fades out every sound effect that is playing.
  Future<Result<void>> stopSfx();

  /// Pad volume, 0.0 to 1.0.
  Future<Result<void>> setSfxVolume(double volume);

  /// One EQ band of [deck], in decibels (-26 to +6; 0 = flat).
  Future<Result<void>> setEqGain(DeckId deck, EqBand band, double gainDb);

  /// Silences (or restores) one EQ band of [deck].
  Future<Result<void>> setEqKill(DeckId deck, EqBand band, bool kill);

  /// The sweep filter of [deck]: -1 = low-pass, 0 = off, +1 = high-pass.
  Future<Result<void>> setFilter(DeckId deck, double value);

  /// Takes the song off [deck] (eject) and frees its memory. The deck's
  /// settings stay.
  Future<Result<void>> unloadTrack(DeckId deck);

  /// The send effect of [deck]. [param] is the echo time in seconds, the
  /// reverb's room size (0..1) or the flanger's seconds per sweep; [amount]
  /// is 0..1. Switching it off lets the tail ring out.
  Future<Result<void>> setDeckEffect(
    DeckId deck,
    DeckEffectType type,
    double param,
    double amount,
    bool enabled,
  );

  /// Loops [length] of the track starting at [start] (both in track time).
  Future<Result<void>> setLoop(DeckId deck, Duration start, Duration length);

  /// Leaves the loop; playback carries on past the loop end.
  Future<Result<void>> clearLoop(DeckId deck);

  /// The exact playhead position right now - fresher than the state stream,
  /// which is up to 100 ms old. Used to place cues and loops precisely.
  Future<Result<Duration>> getPosition(DeckId deck);

  /// [position]: 0.0 = all Deck A, 1.0 = all Deck B.
  Future<Result<void>> setCrossfader(double position, CrossfaderCurve curve);

  /// Keeps the display on while the workspace is open - a mix must not be
  /// interrupted by the screen timing out.
  Future<Result<void>> setScreenAwake(bool awake);

  /// Stops both decks and releases the audio stream.
  Future<Result<void>> stopAll();
}
