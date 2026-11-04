import 'package:get_it/get_it.dart';
import '../../../core/user/current_user_provider.dart';
import '../data/datasources/equalizer_preset_local_datasource.dart';
import '../data/datasources/native_equalizer_datasource.dart';
import '../data/repositories/equalizer_repository_impl.dart';
import '../domain/repositories/equalizer_repository.dart';
import '../domain/usecases/apply_custom_preset_usecase.dart';
import '../domain/usecases/apply_native_preset_usecase.dart';
import '../domain/usecases/delete_custom_preset_usecase.dart';
import '../domain/usecases/get_current_band_levels_usecase.dart';
import '../domain/usecases/get_custom_presets_usecase.dart';
import '../domain/usecases/get_equalizer_capabilities_usecase.dart';
import '../domain/usecases/reset_equalizer_to_flat_usecase.dart';
import '../domain/usecases/save_custom_preset_usecase.dart';
import '../domain/usecases/set_band_level_usecase.dart';
import '../domain/usecases/set_bass_boost_strength_usecase.dart';
import '../domain/usecases/set_equalizer_enabled_usecase.dart';
import '../domain/usecases/set_virtualizer_strength_usecase.dart';
import '../presentation/bloc/equalizer_bloc.dart';

void registerEqualizerDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<NativeEqualizerDataSource>(
      NativeEqualizerDataSource.new,
    )
    ..registerLazySingleton<EqualizerPresetLocalDataSource>(
      EqualizerPresetLocalDataSource.new,
    )
    ..registerLazySingleton<EqualizerRepository>(
      () => EqualizerRepositoryImpl(
        getIt<NativeEqualizerDataSource>(),
        getIt<EqualizerPresetLocalDataSource>(),
        getIt<CurrentUserProvider>(),
      ),
    )
    ..registerLazySingleton<GetEqualizerCapabilitiesUseCase>(
      () => GetEqualizerCapabilitiesUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<SetEqualizerEnabledUseCase>(
      () => SetEqualizerEnabledUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<GetCurrentBandLevelsUseCase>(
      () => GetCurrentBandLevelsUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<SetBandLevelUseCase>(
      () => SetBandLevelUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<ApplyNativePresetUseCase>(
      () => ApplyNativePresetUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<SetBassBoostStrengthUseCase>(
      () => SetBassBoostStrengthUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<SetVirtualizerStrengthUseCase>(
      () => SetVirtualizerStrengthUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<ResetEqualizerToFlatUseCase>(
      () => ResetEqualizerToFlatUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<GetCustomPresetsUseCase>(
      () => GetCustomPresetsUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<SaveCustomPresetUseCase>(
      () => SaveCustomPresetUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<ApplyCustomPresetUseCase>(
      () => ApplyCustomPresetUseCase(getIt<EqualizerRepository>()),
    )
    ..registerLazySingleton<DeleteCustomPresetUseCase>(
      () => DeleteCustomPresetUseCase(getIt<EqualizerRepository>()),
    )
    ..registerFactory<EqualizerBloc>(
      () => EqualizerBloc(
        getCapabilities: getIt<GetEqualizerCapabilitiesUseCase>(),
        setEnabled: getIt<SetEqualizerEnabledUseCase>(),
        getCurrentBandLevels: getIt<GetCurrentBandLevelsUseCase>(),
        setBandLevel: getIt<SetBandLevelUseCase>(),
        applyNativePreset: getIt<ApplyNativePresetUseCase>(),
        setBassBoostStrength: getIt<SetBassBoostStrengthUseCase>(),
        setVirtualizerStrength: getIt<SetVirtualizerStrengthUseCase>(),
        resetToFlat: getIt<ResetEqualizerToFlatUseCase>(),
        getCustomPresets: getIt<GetCustomPresetsUseCase>(),
        saveCustomPreset: getIt<SaveCustomPresetUseCase>(),
        applyCustomPreset: getIt<ApplyCustomPresetUseCase>(),
        deleteCustomPreset: getIt<DeleteCustomPresetUseCase>(),
      ),
    );
}
