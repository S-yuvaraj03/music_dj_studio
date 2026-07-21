import 'package:equatable/equatable.dart';

sealed class LibraryEvent extends Equatable {
  const LibraryEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Dispatched when the Library screen first loads - checks permission
/// (with no prompt), requests it if needed, triggers an incremental
/// scan, then loads cached tracks.
final class LibraryInitializeRequested extends LibraryEvent {
  const LibraryInitializeRequested();
}

/// Pull-to-refresh - triggers an incremental rescan.
final class LibraryRescanRequested extends LibraryEvent {
  const LibraryRescanRequested({this.fullRescan = false});

  final bool fullRescan;

  @override
  List<Object?> get props => <Object?>[fullRescan];
}

/// Dispatched when the app resumes from the background, to catch a
/// permission the user revoked in system Settings while away.
final class LibraryAppResumedRequested extends LibraryEvent {
  const LibraryAppResumedRequested();
}

/// User tapped "Open Settings" from the permanently-denied dialog.
final class LibraryOpenSettingsRequested extends LibraryEvent {
  const LibraryOpenSettingsRequested();
}
