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

final class LibraryPermissionDenied extends LibraryState {
  const LibraryPermissionDenied();
}

/// Emitted while scanning - [tracks] holds whatever was already cached
/// from a previous scan, so the UI can show existing results with a
/// loading indicator overlaid, rather than a blank screen.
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
