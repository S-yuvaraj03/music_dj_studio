import 'package:get_it/get_it.dart';
import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/library/data/datasources/album_art_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_browse_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_engagement_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/media_permission_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/native_library_scanner.dart';
import 'package:music_dj_studio/features/library/data/repositories/library_browse_repository_impl.dart';
import 'package:music_dj_studio/features/library/data/repositories/library_engagement_repository_impl.dart';
import 'package:music_dj_studio/features/library/data/repositories/library_repository_impl.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_engagement_repository.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_repository.dart';
import 'package:music_dj_studio/features/library/domain/usecases/add_recent_search_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/check_media_permission_status_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_albums_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_all_tracks_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_artists_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_favorite_tracks_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_folders_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_most_played_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_recent_searches_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_recently_played_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_tracks_for_album_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_tracks_for_artist_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_use_grid_view_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/is_track_favorite_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/open_app_settings_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/record_track_played_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/rename_album_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/reorder_albums_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/request_media_permission_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/scan_library_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/search_tracks_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/set_use_grid_view_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/toggle_favorite_track_usecase.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/engagement_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_browse_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_bloc.dart';

void registerLibraryDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<NativeLibraryScanner>(NativeLibraryScanner.new)
    ..registerLazySingleton<LibraryLocalDataSource>(
      LibraryLocalDataSource.new,
    )
    ..registerLazySingleton<MediaPermissionDataSource>(
      MediaPermissionDataSource.new,
    )
    ..registerLazySingleton<LibraryRepository>(
      () => LibraryRepositoryImpl(
        getIt<NativeLibraryScanner>(),
        getIt<LibraryLocalDataSource>(),
        getIt<MediaPermissionDataSource>(),
      ),
    )
    ..registerLazySingleton<RequestMediaPermissionUseCase>(
      () => RequestMediaPermissionUseCase(getIt<LibraryRepository>()),
    )
    ..registerLazySingleton<CheckMediaPermissionStatusUseCase>(
      () => CheckMediaPermissionStatusUseCase(getIt<LibraryRepository>()),
    )
    ..registerLazySingleton<OpenAppSettingsUseCase>(
      () => OpenAppSettingsUseCase(getIt<LibraryRepository>()),
    )
    ..registerLazySingleton<ScanLibraryUseCase>(
      () => ScanLibraryUseCase(getIt<LibraryRepository>()),
    )
    ..registerLazySingleton<GetAllTracksUseCase>(
      () => GetAllTracksUseCase(getIt<LibraryRepository>()),
    )
    ..registerFactory<LibraryBloc>(
      () => LibraryBloc(
        requestMediaPermission: getIt<RequestMediaPermissionUseCase>(),
        checkMediaPermissionStatus: getIt<CheckMediaPermissionStatusUseCase>(),
        openAppSettings: getIt<OpenAppSettingsUseCase>(),
        scanLibrary: getIt<ScanLibraryUseCase>(),
        getAllTracks: getIt<GetAllTracksUseCase>(),
      ),
    )
    // --- Day 5 additions below (browsing, search, album overrides) ---
    ..registerLazySingleton<LibraryBrowseLocalDataSource>(
      LibraryBrowseLocalDataSource.new,
    )
    ..registerLazySingleton<AlbumArtDataSource>(AlbumArtDataSource.new)
    ..registerLazySingleton<LibraryBrowseRepository>(
      () => LibraryBrowseRepositoryImpl(
        getIt<LibraryLocalDataSource>(),
        getIt<LibraryBrowseLocalDataSource>(),
      ),
    )
    ..registerLazySingleton<GetAlbumsUseCase>(
      () => GetAlbumsUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<GetArtistsUseCase>(
      () => GetArtistsUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<GetFoldersUseCase>(
      () => GetFoldersUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<GetTracksForAlbumUseCase>(
      () => GetTracksForAlbumUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<GetTracksForArtistUseCase>(
      () => GetTracksForArtistUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<RenameAlbumUseCase>(
      () => RenameAlbumUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<ReorderAlbumsUseCase>(
      () => ReorderAlbumsUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<GetUseGridViewUseCase>(
      () => GetUseGridViewUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<SetUseGridViewUseCase>(
      () => SetUseGridViewUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<SearchTracksUseCase>(
      () => SearchTracksUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<GetRecentSearchesUseCase>(
      () => GetRecentSearchesUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerLazySingleton<AddRecentSearchUseCase>(
      () => AddRecentSearchUseCase(getIt<LibraryBrowseRepository>()),
    )
    ..registerFactory<LibraryBrowseBloc>(
      () => LibraryBrowseBloc(
        getAlbums: getIt<GetAlbumsUseCase>(),
        getArtists: getIt<GetArtistsUseCase>(),
        getFolders: getIt<GetFoldersUseCase>(),
        getUseGridView: getIt<GetUseGridViewUseCase>(),
        setUseGridView: getIt<SetUseGridViewUseCase>(),
        renameAlbum: getIt<RenameAlbumUseCase>(),
        reorderAlbums: getIt<ReorderAlbumsUseCase>(),
      ),
    )
    ..registerFactory<SearchBloc>(
      () => SearchBloc(
        searchTracks: getIt<SearchTracksUseCase>(),
        getRecentSearches: getIt<GetRecentSearchesUseCase>(),
        addRecentSearch: getIt<AddRecentSearchUseCase>(),
      ),
    )
    // --- Day 6 additions below (favorites, recently played, most played) ---
    ..registerLazySingleton<LibraryEngagementLocalDataSource>(
      LibraryEngagementLocalDataSource.new,
    )
    ..registerLazySingleton<LibraryEngagementRepository>(
      () => LibraryEngagementRepositoryImpl(
        getIt<LibraryEngagementLocalDataSource>(),
        getIt<LibraryLocalDataSource>(),
        getIt<CurrentUserProvider>(),
      ),
    )
    ..registerLazySingleton<IsTrackFavoriteUseCase>(
      () => IsTrackFavoriteUseCase(getIt<LibraryEngagementRepository>()),
    )
    ..registerLazySingleton<ToggleFavoriteTrackUseCase>(
      () => ToggleFavoriteTrackUseCase(getIt<LibraryEngagementRepository>()),
    )
    ..registerLazySingleton<GetFavoriteTracksUseCase>(
      () => GetFavoriteTracksUseCase(getIt<LibraryEngagementRepository>()),
    )
    ..registerLazySingleton<RecordTrackPlayedUseCase>(
      () => RecordTrackPlayedUseCase(getIt<LibraryEngagementRepository>()),
    )
    ..registerLazySingleton<GetRecentlyPlayedUseCase>(
      () => GetRecentlyPlayedUseCase(getIt<LibraryEngagementRepository>()),
    )
    ..registerLazySingleton<GetMostPlayedUseCase>(
      () => GetMostPlayedUseCase(getIt<LibraryEngagementRepository>()),
    )
    ..registerFactory<EngagementBloc>(
      () => EngagementBloc(
        getFavoriteTracks: getIt<GetFavoriteTracksUseCase>(),
        getRecentlyPlayed: getIt<GetRecentlyPlayedUseCase>(),
        getMostPlayed: getIt<GetMostPlayedUseCase>(),
        toggleFavoriteTrack: getIt<ToggleFavoriteTrackUseCase>(),
        recordTrackPlayed: getIt<RecordTrackPlayedUseCase>(),
      ),
    );
}
