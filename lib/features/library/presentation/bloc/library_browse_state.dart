import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';
import 'package:music_dj_studio/features/library/domain/entities/artist.dart';
import 'package:music_dj_studio/features/library/domain/entities/folder_group.dart';

/// Deliberately a single concrete state (not a sealed hierarchy) - the
/// Browse screen holds three independent lists (Albums/Artists/Folders)
/// plus a view-mode toggle that all coexist and update independently as
/// tabs are switched, which fits a "view model" shape better than a
/// mutually-exclusive sealed state machine.
class LibraryBrowseState extends Equatable {
  const LibraryBrowseState({
    this.albums = const <Album>[],
    this.artists = const <Artist>[],
    this.folders = const <FolderGroup>[],
    this.useGridView = true,
    this.isLoading = false,
    this.failure,
  });

  final List<Album> albums;
  final List<Artist> artists;
  final List<FolderGroup> folders;
  final bool useGridView;
  final bool isLoading;
  final Failure? failure;

  LibraryBrowseState copyWith({
    List<Album>? albums,
    List<Artist>? artists,
    List<FolderGroup>? folders,
    bool? useGridView,
    bool? isLoading,
    Failure? failure,
  }) {
    return LibraryBrowseState(
      albums: albums ?? this.albums,
      artists: artists ?? this.artists,
      folders: folders ?? this.folders,
      useGridView: useGridView ?? this.useGridView,
      isLoading: isLoading ?? this.isLoading,
      failure: failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        albums,
        artists,
        folders,
        useGridView,
        isLoading,
        failure,
      ];
}
