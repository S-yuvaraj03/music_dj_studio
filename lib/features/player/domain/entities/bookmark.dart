import 'package:equatable/equatable.dart';

/// A saved playback position within a track, with an optional label.
class Bookmark extends Equatable {
  const Bookmark({
    required this.id,
    required this.trackId,
    required this.positionMs,
    required this.createdAtEpochMs,
    this.label,
  });

  final String id;
  final String trackId;
  final int positionMs;
  final String? label;
  final int createdAtEpochMs;

  @override
  List<Object?> get props =>
      <Object?>[id, trackId, positionMs, label, createdAtEpochMs];
}
