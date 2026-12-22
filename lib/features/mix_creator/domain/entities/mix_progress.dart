import 'package:equatable/equatable.dart';

enum MixStage { analyzing, rendering, saving, done, failed, cancelled }

/// The finished mix.
class MixResult extends Equatable {
  const MixResult({
    required this.displayName,
    required this.uri,
    required this.sizeBytes,
    required this.durationSeconds,
  });

  final String displayName;

  /// Where it was saved (a content URI on Android 10+, a path before that).
  final String uri;
  final int sizeBytes;
  final double durationSeconds;

  @override
  List<Object?> get props =>
      <Object?>[displayName, uri, sizeBytes, durationSeconds];
}

/// One update from the mix being made.
class MixProgress extends Equatable {
  const MixProgress({
    required this.stage,
    required this.fraction,
    this.detail = '',
    this.result,
    this.message,
  });

  final MixStage stage;

  /// 0..1 over the whole job (analysing, mixing and saving together).
  final double fraction;

  /// What is happening, in words ("Analyzing song 2 of 4").
  final String detail;

  /// Set when [stage] is [MixStage.done].
  final MixResult? result;

  /// Set when [stage] is [MixStage.failed]: what went wrong.
  final String? message;

  @override
  List<Object?> get props =>
      <Object?>[stage, fraction, detail, result, message];
}
