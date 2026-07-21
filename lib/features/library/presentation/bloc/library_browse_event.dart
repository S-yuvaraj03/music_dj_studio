import 'package:equatable/equatable.dart';

sealed class LibraryBrowseEvent extends Equatable {
  const LibraryBrowseEvent();

  @override
  List<Object?> get props => <Object?>[];
}

final class BrowseAlbumsRequested extends LibraryBrowseEvent {
  const BrowseAlbumsRequested();
}

final class BrowseArtistsRequested extends LibraryBrowseEvent {
  const BrowseArtistsRequested();
}

final class BrowseFoldersRequested extends LibraryBrowseEvent {
  const BrowseFoldersRequested();
}

final class BrowseToggleViewModeRequested extends LibraryBrowseEvent {
  const BrowseToggleViewModeRequested();
}

final class BrowseRenameAlbumRequested extends LibraryBrowseEvent {
  const BrowseRenameAlbumRequested({
    required this.albumId,
    required this.newName,
  });

  final String albumId;
  final String newName;

  @override
  List<Object?> get props => <Object?>[albumId, newName];
}

final class BrowseReorderAlbumsRequested extends LibraryBrowseEvent {
  const BrowseReorderAlbumsRequested(this.orderedAlbumIds);

  final List<String> orderedAlbumIds;

  @override
  List<Object?> get props => <Object?>[orderedAlbumIds];
}
