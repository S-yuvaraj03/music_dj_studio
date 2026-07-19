import 'package:get_it/get_it.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/media_permission_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/native_library_scanner.dart';
import 'package:music_dj_studio/features/library/data/repositories/library_repository_impl.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_repository.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_all_tracks_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/request_media_permission_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/scan_library_usecase.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_bloc.dart';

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
    ..registerLazySingleton<ScanLibraryUseCase>(
      () => ScanLibraryUseCase(getIt<LibraryRepository>()),
    )
    ..registerLazySingleton<GetAllTracksUseCase>(
      () => GetAllTracksUseCase(getIt<LibraryRepository>()),
    )
    ..registerFactory<LibraryBloc>(
      () => LibraryBloc(
        requestMediaPermission: getIt<RequestMediaPermissionUseCase>(),
        scanLibrary: getIt<ScanLibraryUseCase>(),
        getAllTracks: getIt<GetAllTracksUseCase>(),
      ),
    );
}
