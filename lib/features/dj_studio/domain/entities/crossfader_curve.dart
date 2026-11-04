/// How the crossfader position (0.0 = all Deck A, 1.0 = all Deck B)
/// maps to each deck's volume. The math itself runs natively (inside the
/// audio engine, under the same lock as the audio callback); this enum is
/// just the vocabulary shared across the channel boundary.
enum CrossfaderCurve {
  /// gainA = 1 - p, gainB = p. Textbook linear fade. At the center each
  /// deck plays at half amplitude (about -6 dB), a slight loudness dip.
  linear(0),

  /// gainA = cos(p * pi/2), gainB = sin(p * pi/2). Keeps combined power
  /// constant through the fade, so the center doesn't dip in loudness.
  equalPower(1),

  /// Both decks stay at full volume until the fader passes the center,
  /// then the far deck fades out. Common on DJ mixers. Both decks at
  /// full volume can get loud, and the engine's safety clamp may clip.
  fullCenter(2);

  const CrossfaderCurve(this.nativeId);

  /// Must match the kCurve* constants in dj_audio_engine.h.
  final int nativeId;
}
