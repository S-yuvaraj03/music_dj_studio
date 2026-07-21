import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';
import 'package:music_dj_studio/features/library/domain/entities/artist.dart';
import 'package:music_dj_studio/features/library/domain/entities/folder_group.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_albums_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_artists_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_folders_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_use_grid_view_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/rename_album_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/reorder_albums_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/set_use_grid_view_usecase.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_browse_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_browse_state.dart';

class LibraryBrowseBloc extends Bloc<LibraryBrowseEvent, LibraryBrowseState> {
  LibraryBrowseBloc({
    required GetAlbumsUseCase getAlbums,
    required GetArtistsUseCase getArtists,
    required GetFoldersUseCase getFolders,
    required GetUseGridViewUseCase getUseGridView,
    required SetUseGridViewUseCase setUseGridView,
    required RenameAlbumUseCase renameAlbum,
    required ReorderAlbumsUseCase reorderAlbums,
  })  : _getAlbums = getAlbums,
        _getArtists = getArtists,
        _getFolders = getFolders,
        _getUseGridView = getUseGridView,
        _setUseGridView = setUseGridView,
        _renameAlbum = renameAlbum,
        _reorderAlbums = reorderAlbums,
        super(const LibraryBrowseState()) {
    on<BrowseAlbumsRequested>(_onAlbumsRequested);
    on<BrowseArtistsRequested>(_onArtistsRequested);
    on<BrowseFoldersRequested>(_onFoldersRequested);
    on<BrowseToggleViewModeRequested>(_onToggleViewMode);
    on<BrowseRenameAlbumRequested>(_onRenameAlbum);
    on<BrowseReorderAlbumsRequested>(_onReorderAlbums);
  }

  final GetAlbumsUseCase _getAlbums;
  final GetArtistsUseCase _getArtists;
  final GetFoldersUseCase _getFolders;
  final GetUseGridViewUseCase _getUseGridView;
  final SetUseGridViewUseCase _setUseGridView;
  final RenameAlbumUseCase _renameAlbum;
  final ReorderAlbumsUseCase _reorderAlbums;

  Future<void> _onAlbumsRequested(
    BrowseAlbumsRequested event,
    Emitter<LibraryBrowseState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    final bool useGrid =
        (await _getUseGridView(const NoParams())).valueOrNull ?? true;
    final Result<List<Album>> result = await _getAlbums(const NoParams());

    switch (result) {
      case Success<List<Album>>(:final data):
        emit(
          state.copyWith(
            albums: data,
            useGridView: useGrid,
            isLoading: false,
          ),
        );
      case Error<List<Album>>(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onArtistsRequested(
    BrowseArtistsRequested event,
    Emitter<LibraryBrowseState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    final Result<List<Artist>> result = await _getArtists(const NoParams());

    switch (result) {
      case Success<List<Artist>>(:final data):
        emit(state.copyWith(artists: data, isLoading: false));
      case Error<List<Artist>>(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onFoldersRequested(
    BrowseFoldersRequested event,
    Emitter<LibraryBrowseState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    final Result<List<FolderGroup>> result =
        await _getFolders(const NoParams());

    switch (result) {
      case Success<List<FolderGroup>>(:final data):
        emit(state.copyWith(folders: data, isLoading: false));
      case Error<List<FolderGroup>>(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onToggleViewMode(
    BrowseToggleViewModeRequested event,
    Emitter<LibraryBrowseState> emit,
  ) async {
    final bool newValue = !state.useGridView;
    await _setUseGridView(SetUseGridViewParams(newValue));
    emit(state.copyWith(useGridView: newValue));
  }

  Future<void> _onRenameAlbum(
    BrowseRenameAlbumRequested event,
    Emitter<LibraryBrowseState> emit,
  ) async {
    await _renameAlbum(
      RenameAlbumParams(albumId: event.albumId, newName: event.newName),
    );
    add(const BrowseAlbumsRequested());
  }

  Future<void> _onReorderAlbums(
    BrowseReorderAlbumsRequested event,
    Emitter<LibraryBrowseState> emit,
  ) async {
    await _reorderAlbums(ReorderAlbumsParams(event.orderedAlbumIds));
    add(const BrowseAlbumsRequested());
  }
}
