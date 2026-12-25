import 'package:flutter/services.dart';

import '../../domain/entities/mix_progress.dart';

/// Channel names - must match MainActivity.kt exactly.
const String mixCreatorMethodChannelName = 'com.musicdjstudio/mix_creator';
const String mixCreatorEventChannelName = 'com.musicdjstudio/mix_creator_events';

/// The only class that talks to the native Mix Creator.
class NativeMixCreatorDataSource {
  const NativeMixCreatorDataSource();

  static const MethodChannel _channel = MethodChannel(
    mixCreatorMethodChannelName,
  );
  static const EventChannel _events = EventChannel(
    mixCreatorEventChannelName,
  );

  // ONE shared broadcast stream: on Android a second platform listen on the
  // same EventChannel replaces the first.
  static final Stream<MixProgress> _progress =
      _events.receiveBroadcastStream().map(_parse);

  Stream<MixProgress> get progress => _progress;

  /// [raw] is a map: stage, progress, detail and - depending on the stage -
  /// message (failed) or displayName / uri / sizeBytes / durationSeconds (done).
  static MixProgress _parse(dynamic raw) {
    final Map<Object?, Object?> m = raw as Map<Object?, Object?>;
    final MixStage stage = switch (m['stage']) {
      'analyzing' => MixStage.analyzing,
      'rendering' => MixStage.rendering,
      'saving' => MixStage.saving,
      'done' => MixStage.done,
      'cancelled' => MixStage.cancelled,
      _ => MixStage.failed,
    };
    return MixProgress(
      stage: stage,
      fraction: (m['progress'] as num?)?.toDouble() ?? 0,
      detail: m['detail'] as String? ?? '',
      message: stage == MixStage.failed
          ? (m['message'] as String? ?? 'The mix could not be made.')
          : null,
      result: stage == MixStage.done
          ? MixResult(
              displayName: m['displayName'] as String? ?? 'Mix',
              uri: m['uri'] as String? ?? '',
              sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
              durationSeconds: (m['durationSeconds'] as num?)?.toDouble() ?? 0,
            )
          : null,
    );
  }

  Future<void> start({
    required List<String> paths,
    required List<String> titles,
    required List<double> trimStarts,
    required List<double> trimEnds,
    required int style,
    required double transitionSeconds,
    required bool beatMatch,
    required bool normalize,
    required bool autoTrim,
  }) {
    return _channel.invokeMethod<void>('startMix', <String, Object>{
      'paths': paths,
      'titles': titles,
      'trimStarts': trimStarts,
      'trimEnds': trimEnds,
      'style': style,
      'transitionSeconds': transitionSeconds,
      'beatMatch': beatMatch,
      'normalize': normalize,
      'autoTrim': autoTrim,
    });
  }

  Future<void> cancel() => _channel.invokeMethod<void>('cancelMix');
}
