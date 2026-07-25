import 'package:get_it/get_it.dart';
import 'package:music_dj_studio/core/routing/auth_status_notifier.dart';
import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/auth/data/datasources/auth_current_user_provider_impl.dart';
import 'package:music_dj_studio/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:music_dj_studio/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:music_dj_studio/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:music_dj_studio/features/auth/domain/repositories/auth_repository.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/get_all_cached_profiles_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/get_cached_profile_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/sign_in_with_apple_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/sign_in_with_google_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/sign_out_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/switch_profile_usecase.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_bloc.dart';

/// Registers every Auth-feature dependency. Called once from
/// `core/di/injection_container.dart`'s [configureDependencies].
void registerAuthDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<AuthRemoteDataSource>(AuthRemoteDataSource.new)
    ..registerLazySingleton<AuthLocalDataSource>(AuthLocalDataSource.new)
    ..registerLazySingleton<CurrentUserProvider>(
      () => AuthCurrentUserProviderImpl(getIt<AuthLocalDataSource>()),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        getIt<AuthRemoteDataSource>(),
        getIt<AuthLocalDataSource>(),
      ),
    )
    ..registerLazySingleton<GetCachedProfileUseCase>(
      () => GetCachedProfileUseCase(getIt<AuthRepository>()),
    )
    ..registerLazySingleton<GetAllCachedProfilesUseCase>(
      () => GetAllCachedProfilesUseCase(getIt<AuthRepository>()),
    )
    ..registerLazySingleton<SignInWithGoogleUseCase>(
      () => SignInWithGoogleUseCase(getIt<AuthRepository>()),
    )
    ..registerLazySingleton<SignInWithAppleUseCase>(
      () => SignInWithAppleUseCase(getIt<AuthRepository>()),
    )
    ..registerLazySingleton<SignOutUseCase>(
      () => SignOutUseCase(getIt<AuthRepository>()),
    )
    ..registerLazySingleton<SwitchProfileUseCase>(
      () => SwitchProfileUseCase(getIt<AuthRepository>()),
    )
    ..registerFactory<AuthBloc>(
      () => AuthBloc(
        getCachedProfile: getIt<GetCachedProfileUseCase>(),
        signInWithGoogle: getIt<SignInWithGoogleUseCase>(),
        signInWithApple: getIt<SignInWithAppleUseCase>(),
        signOut: getIt<SignOutUseCase>(),
        switchProfile: getIt<SwitchProfileUseCase>(),
        authStatusNotifier: getIt<AuthStatusNotifier>(),
      ),
    );
}
