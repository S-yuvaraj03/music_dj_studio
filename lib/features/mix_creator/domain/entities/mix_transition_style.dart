/// How two songs are joined.
///
/// The ORDER of these values must match the native side (TransitionStyle in
/// mix_plan.h): the index is what crosses the platform channel.
enum MixTransitionStyle {
  crossfade(
    'Crossfade',
    'A smooth blend: the first song fades out while the next fades in.',
  ),
  bassSwap(
    'Bass swap',
    'Both songs at full volume; the next song\'s bass takes over from the '
        'first one half way through.',
  ),
  filterSweep(
    'Filter sweep',
    'The first song is filtered away while the next one opens up from a '
        'thin, tinny sound.',
  );

  const MixTransitionStyle(this.label, this.description);

  final String label;
  final String description;
}
