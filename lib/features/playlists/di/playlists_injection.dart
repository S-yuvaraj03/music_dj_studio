import 'package:get_it/get_it.dart';
import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/playlists/data/datasources/playlist_local_datasource.dart';
import 'package:music_dj_studio/features/playlists/data/datasources/playlist_remote_datasource.dart';
import 'package:music_dj_studio/features/playlists/data/repositories/playlist_repository_impl.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/add_track_to_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/create_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/delete_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/get_playlists_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/remove_track_from_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/rename_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/reorder_playlist_tracks_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/reorder_playlists_usecase.dart';
import 'package:music_dj_studio/features/playlists/domain/usecases/toggle_favorite_playlist_usecase.dart';
import 'package:music_dj_studio/features/playlists/presentation/bloc/playlists_bloc.dart';

/// Registers every Playlists-feature dependency. Called once from
/// `core/di/injection_container.dart`'s `configureDependencies`.
///
/// Note: `CurrentUserProvider` is registered by the Auth feature
/// (`auth_injection.dart`) - Playlists only consumes the abstract
/// interface, never Auth's concrete classes, per Clean Architecture.
void registerPlaylistsDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<PlaylistLocalDataSource>(
      PlaylistLocalDataSource.new,
    )
    ..registerLazySingleton<PlaylistRemoteDataSource>(
      PlaylistRemoteDataSource.new,
    )
    ..registerLazySingleton<PlaylistRepository>(
      () => PlaylistRepositoryImpl(
        getIt<PlaylistLocalDataSource>(),
        getIt<PlaylistRemoteDataSource>(),
        getIt<CurrentUserProvider>(),
      ),
    )
    ..registerLazySingleton<GetPlaylistsUseCase>(
      () => GetPlaylistsUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<CreatePlaylistUseCase>(
      () => CreatePlaylistUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<RenamePlaylistUseCase>(
      () => RenamePlaylistUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<DeletePlaylistUseCase>(
      () => DeletePlaylistUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<ReorderPlaylistsUseCase>(
      () => ReorderPlaylistsUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<ToggleFavoritePlaylistUseCase>(
      () => ToggleFavoritePlaylistUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<AddTrackToPlaylistUseCase>(
      () => AddTrackToPlaylistUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<RemoveTrackFromPlaylistUseCase>(
      () => RemoveTrackFromPlaylistUseCase(getIt<PlaylistRepository>()),
    )
    ..registerLazySingleton<ReorderPlaylistTracksUseCase>(
      () => ReorderPlaylistTracksUseCase(getIt<PlaylistRepository>()),
    )
    ..registerFactory<PlaylistsBloc>(
      () => PlaylistsBloc(
        getPlaylists: getIt<GetPlaylistsUseCase>(),
        createPlaylist: getIt<CreatePlaylistUseCase>(),
        renamePlaylist: getIt<RenamePlaylistUseCase>(),
        deletePlaylist: getIt<DeletePlaylistUseCase>(),
        reorderPlaylists: getIt<ReorderPlaylistsUseCase>(),
        toggleFavoritePlaylist: getIt<ToggleFavoritePlaylistUseCase>(),
        addTrackToPlaylist: getIt<AddTrackToPlaylistUseCase>(),
        removeTrackFromPlaylist: getIt<RemoveTrackFromPlaylistUseCase>(),
        reorderPlaylistTracks: getIt<ReorderPlaylistTracksUseCase>(),
      ),
    );
}
