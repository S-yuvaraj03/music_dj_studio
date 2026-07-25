/// Mirrors the native player's actual playback engine state - kept as a
/// simple enum here (not a sealed class) since, unlike Result/Failure,
/// there's no payload difference between these states worth branching on
/// structurally; a plain enum switch is simpler and equally exhaustive.
enum PlaybackStatus { idle, buffering, playing, paused, completed }
