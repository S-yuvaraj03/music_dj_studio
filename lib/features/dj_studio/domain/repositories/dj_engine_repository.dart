import '../../../../core/error/result.dart';
import '../../../library/domain/entities/track.dart';
import '../entities/crossfader_curve.dart';
import '../entities/deck_id.dart';
import '../entities/dj_deck_state.dart';

/// Everything the DJ workspace asks of the native audio engine. The
/// implementation wraps the Oboe/C++ engine behind Method Channels.
abstract interface class DjEngineRepository {
  /// Live position / duration / play state of both decks, pushed by the
  /// engine (about 10x a second, and only when something changed).
  Stream<List<DjDeckState>> get deckStates;

  /// Decodes [track] and starts playing it on [deck].
  Future<Result<void>> loadTrack(DeckId deck, Track track);

  Future<Result<void>> play(DeckId deck);
  Future<Result<void>> pause(DeckId deck);

  /// Click-free while audible; never changes play/pause.
  Future<Result<void>> seek(DeckId deck, Duration position);

  /// Per-deck channel volume, 0.0 to 1.0 (multiplied with the crossfader).
  Future<Result<void>> setChannelGain(DeckId deck, double gain);

  /// Playback rate, 1.0 = normal. Speed and pitch move together.
  Future<Result<void>> setRate(DeckId deck, double rate);

  /// [position]: 0.0 = all Deck A, 1.0 = all Deck B.
  Future<Result<void>> setCrossfader(double position, CrossfaderCurve curve);

  /// Keeps the display on while the workspace is open - a mix must not be
  /// interrupted by the screen timing out.
  Future<Result<void>> setScreenAwake(bool awake);

  /// Stops both decks and releases the audio stream.
  Future<Result<void>> stopAll();
}
