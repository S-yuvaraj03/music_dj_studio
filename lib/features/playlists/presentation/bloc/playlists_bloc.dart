import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/entities/playlist.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/add_track_to_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/create_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/delete_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/get_playlists_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/remove_track_from_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/rename_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/reorder_playlist_tracks_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/reorder_playlists_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/toggle_favorite_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/presentation/bloc/playlists_event.dart';
import 'package:music_dj_studio/features/playlists/presentation/bloc/playlists_state.dart';

class PlaylistsBloc extends Bloc<PlaylistsEvent, PlaylistsState> {
  PlaylistsBloc({
    required GetPlaylistsUseCase getPlaylists,
    required CreatePlaylistUseCase createPlaylist,
    required RenamePlaylistUseCase renamePlaylist,
    required DeletePlaylistUseCase deletePlaylist,
    required ReorderPlaylistsUseCase reorderPlaylists,
    required ToggleFavoritePlaylistUseCase toggleFavoritePlaylist,
    required AddTrackToPlaylistUseCase addTrackToPlaylist,
    required RemoveTrackFromPlaylistUseCase removeTrackFromPlaylist,
    required ReorderPlaylistTracksUseCase reorderPlaylistTracks,
  })  : _getPlaylists = getPlaylists,
        _createPlaylist = createPlaylist,
        _renamePlaylist = renamePlaylist,
        _deletePlaylist = deletePlaylist,
        _reorderPlaylists = reorderPlaylists,
        _toggleFavoritePlaylist = toggleFavoritePlaylist,
        _addTrackToPlaylist = addTrackToPlaylist,
        _removeTrackFromPlaylist = removeTrackFromPlaylist,
        _reorderPlaylistTracks = reorderPlaylistTracks,
        super(const PlaylistsInitial()) {
    on<PlaylistsLoadRequested>(_onLoad);
    on<PlaylistsCreateRequested>(_onCreate);
    on<PlaylistsRenameRequested>(_onRename);
    on<PlaylistsDeleteRequested>(_onDelete);
    on<PlaylistsReorderRequested>(_onReorder);
    on<PlaylistsToggleFavoriteRequested>(_onToggleFavorite);
    on<PlaylistsAddTrackRequested>(_onAddTrack);
    on<PlaylistsRemoveTrackRequested>(_onRemoveTrack);
    on<PlaylistsReorderTracksRequested>(_onReorderTracks);
  }

  final GetPlaylistsUseCase _getPlaylists;
  final CreatePlaylistUseCase _createPlaylist;
  final RenamePlaylistUseCase _renamePlaylist;
  final DeletePlaylistUseCase _deletePlaylist;
  final ReorderPlaylistsUseCase _reorderPlaylists;
  final ToggleFavoritePlaylistUseCase _toggleFavoritePlaylist;
  final AddTrackToPlaylistUseCase _addTrackToPlaylist;
  final RemoveTrackFromPlaylistUseCase _removeTrackFromPlaylist;
  final ReorderPlaylistTracksUseCase _reorderPlaylistTracks;

  Future<void> _onLoad(
    PlaylistsLoadRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    final Result<List<Playlist>> result =
        await _getPlaylists(const NoParams());
    switch (result) {
      case Success<List<Playlist>>(:final data):
        emit(PlaylistsLoaded(data));
      case Error<List<Playlist>>(:final failure):
        emit(PlaylistsFailureState(failure));
    }
  }

  Future<void> _onCreate(
    PlaylistsCreateRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _createPlaylist(CreatePlaylistParams(event.name));
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }

  Future<void> _onRename(
    PlaylistsRenameRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _renamePlaylist(
      RenamePlaylistParams(
        playlistId: event.playlistId,
        newName: event.newName,
      ),
    );
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }

  Future<void> _onDelete(
    PlaylistsDeleteRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _deletePlaylist(DeletePlaylistParams(event.playlistId));
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }

  Future<void> _onReorder(
    PlaylistsReorderRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _reorderPlaylists(ReorderPlaylistsParams(event.orderedPlaylistIds));
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }

  Future<void> _onToggleFavorite(
    PlaylistsToggleFavoriteRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _toggleFavoritePlaylist(
      ToggleFavoritePlaylistParams(event.playlistId),
    );
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }

  Future<void> _onAddTrack(
    PlaylistsAddTrackRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _addTrackToPlaylist(
      AddTrackToPlaylistParams(
        playlistId: event.playlistId,
        trackId: event.trackId,
      ),
    );
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }

  Future<void> _onRemoveTrack(
    PlaylistsRemoveTrackRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _removeTrackFromPlaylist(
      RemoveTrackFromPlaylistParams(
        playlistId: event.playlistId,
        trackId: event.trackId,
      ),
    );
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }

  Future<void> _onReorderTracks(
    PlaylistsReorderTracksRequested event,
    Emitter<PlaylistsState> emit,
  ) async {
    await _reorderPlaylistTracks(
      ReorderPlaylistTracksParams(
        playlistId: event.playlistId,
        orderedTrackIds: event.orderedTrackIds,
      ),
    );
    await _onLoad(const PlaylistsLoadRequested(), emit);
  }
}
