import 'package:equatable/equatable.dart';

import 'mix_limits.dart';
import 'mix_transition_style.dart';

/// How the songs of a mix are joined.
class MixSettings extends Equatable {
  const MixSettings({
    this.style = MixTransitionStyle.crossfade,
    this.transitionSeconds = MixLimits.defaultTransitionSeconds,
    this.beatMatch = true,
  });

  final MixTransitionStyle style;

  /// The wanted length of each transition. Shorter songs get shorter ones.
  final double transitionSeconds;

  /// Speed the next song up or down a little (up to 12%) and start it on a
  /// beat, so the two songs' beats line up.
  final bool beatMatch;

  MixSettings copyWith({
    MixTransitionStyle? style,
    double? transitionSeconds,
    bool? beatMatch,
  }) {
    return MixSettings(
      style: style ?? this.style,
      transitionSeconds: transitionSeconds ?? this.transitionSeconds,
      beatMatch: beatMatch ?? this.beatMatch,
    );
  }

  @override
  List<Object?> get props => <Object?>[style, transitionSeconds, beatMatch];
}
