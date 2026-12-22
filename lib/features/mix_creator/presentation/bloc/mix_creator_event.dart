import '../../../library/domain/entities/track.dart';
import '../../domain/entities/mix_progress.dart';
import '../../domain/entities/mix_transition_style.dart';

sealed class MixCreatorEvent {
  const MixCreatorEvent();
}

/// The screen opened: load the library and start listening to progress.
final class MixCreatorStarted extends MixCreatorEvent {
  const MixCreatorStarted();
}

final class MixSongAdded extends MixCreatorEvent {
  const MixSongAdded(this.track);

  final Track track;
}

final class MixSongRemoved extends MixCreatorEvent {
  const MixSongRemoved(this.index);

  final int index;
}

final class MixSongMovedUp extends MixCreatorEvent {
  const MixSongMovedUp(this.index);

  final int index;
}

final class MixSongMovedDown extends MixCreatorEvent {
  const MixSongMovedDown(this.index);

  final int index;
}

final class MixStyleChanged extends MixCreatorEvent {
  const MixStyleChanged(this.style);

  final MixTransitionStyle style;
}

final class MixLengthChanged extends MixCreatorEvent {
  const MixLengthChanged(this.seconds);

  final double seconds;
}

final class MixBeatMatchChanged extends MixCreatorEvent {
  const MixBeatMatchChanged({required this.enabled});

  final bool enabled;
}

final class MixCreatePressed extends MixCreatorEvent {
  const MixCreatePressed();
}

final class MixCancelPressed extends MixCreatorEvent {
  const MixCancelPressed();
}

/// Internal: an update arrived from the native side.
final class MixProgressReceived extends MixCreatorEvent {
  const MixProgressReceived(this.progress);

  final MixProgress progress;
}

/// "Make another" after a finished mix, or "Back" after a failed one.
final class MixReturnedToEditing extends MixCreatorEvent {
  const MixReturnedToEditing();
}
