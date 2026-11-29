import '../../../../core/error/result.dart';

/// What the DJ workspace needs to know about - and ask of - the app's main
/// music player, so the two never play over each other.
///
/// Declared here, in the DJ feature's own domain, so the DJ code never
/// depends on the Player feature's internals; the data layer binds this
/// to the real player.
abstract interface class MainPlayerGateway {
  /// True while the main player is playing.
  Stream<bool> get isPlaying;

  Future<Result<void>> pause();
}
