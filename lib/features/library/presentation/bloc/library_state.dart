import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

sealed class LibraryState extends Equatable {
  const LibraryState();

  @override
  List<Object?> get props => <Object?>[];
}

final class LibraryInitial extends LibraryState {
  const LibraryInitial();
}

/// [isPermanentlyDenied] distinguishes "can still show the system
/// dialog again" from "must be directed to Settings" - the UI shows a
/// different action for each (a Grant Access button vs. a popup
/// explaining they need to enable it manually).
final class LibraryPermissionDenied extends LibraryState {
  const LibraryPermissionDenied({required this.isPermanentlyDenied});

  final bool isPermanentlyDenied;

  @override
  List<Object?> get props => <Object?>[isPermanentlyDenied];
}

final class LibraryScanning extends LibraryState {
  const LibraryScanning(this.tracks);

  final List<Track> tracks;

  @override
  List<Object?> get props => <Object?>[tracks];
}

final class LibraryLoaded extends LibraryState {
  const LibraryLoaded(this.tracks);

  final List<Track> tracks;

  @override
  List<Object?> get props => <Object?>[tracks];
}

final class LibraryFailureState extends LibraryState {
  const LibraryFailureState(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => <Object?>[failure];
}
