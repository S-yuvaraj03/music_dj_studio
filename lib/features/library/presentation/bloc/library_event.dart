import 'package:equatable/equatable.dart';

sealed class LibraryEvent extends Equatable {
  const LibraryEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Dispatched when the Library screen first loads - requests permission
/// (if needed), triggers an incremental scan, then loads cached tracks.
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
