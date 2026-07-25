import 'package:equatable/equatable.dart';

sealed class PlaylistsEvent extends Equatable {
  const PlaylistsEvent();

  @override
  List<Object?> get props => <Object?>[];
}

final class PlaylistsLoadRequested extends PlaylistsEvent {
  const PlaylistsLoadRequested();
}

final class PlaylistsCreateRequested extends PlaylistsEvent {
  const PlaylistsCreateRequested(this.name);

  final String name;

  @override
  List<Object?> get props => <Object?>[name];
}

final class PlaylistsRenameRequested extends PlaylistsEvent {
  const PlaylistsRenameRequested({
    required this.playlistId,
    required this.newName,
  });

  final String playlistId;
  final String newName;

  @override
  List<Object?> get props => <Object?>[playlistId, newName];
}

final class PlaylistsDeleteRequested extends PlaylistsEvent {
  const PlaylistsDeleteRequested(this.playlistId);

  final String playlistId;

  @override
  List<Object?> get props => <Object?>[playlistId];
}

final class PlaylistsReorderRequested extends PlaylistsEvent {
  const PlaylistsReorderRequested(this.orderedPlaylistIds);

  final List<String> orderedPlaylistIds;

  @override
  List<Object?> get props => <Object?>[orderedPlaylistIds];
}

final class PlaylistsToggleFavoriteRequested extends PlaylistsEvent {
  const PlaylistsToggleFavoriteRequested(this.playlistId);

  final String playlistId;

  @override
  List<Object?> get props => <Object?>[playlistId];
}

final class PlaylistsAddTrackRequested extends PlaylistsEvent {
  const PlaylistsAddTrackRequested({
    required this.playlistId,
    required this.trackId,
  });

  final String playlistId;
  final String trackId;

  @override
  List<Object?> get props => <Object?>[playlistId, trackId];
}

final class PlaylistsRemoveTrackRequested extends PlaylistsEvent {
  const PlaylistsRemoveTrackRequested({
    required this.playlistId,
    required this.trackId,
  });

  final String playlistId;
  final String trackId;

  @override
  List<Object?> get props => <Object?>[playlistId, trackId];
}

final class PlaylistsReorderTracksRequested extends PlaylistsEvent {
  const PlaylistsReorderTracksRequested({
    required this.playlistId,
    required this.orderedTrackIds,
  });

  final String playlistId;
  final List<String> orderedTrackIds;

  @override
  List<Object?> get props => <Object?>[playlistId, orderedTrackIds];
}
