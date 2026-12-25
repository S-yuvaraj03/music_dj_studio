import 'package:get_it/get_it.dart';

import '../../../core/user/current_user_provider.dart';
import '../../library/domain/usecases/get_all_tracks_usecase.dart';
import '../../player/domain/repositories/player_repository.dart';
import '../data/datasources/hot_cue_local_datasource.dart';
import '../data/datasources/native_dj_engine_datasource.dart';
import '../data/repositories/hot_cue_repository_impl.dart';
import '../data/repositories/dj_engine_repository_impl.dart';
import '../data/repositories/main_player_gateway_impl.dart';
import '../domain/repositories/dj_engine_repository.dart';
import '../domain/repositories/hot_cue_repository.dart';
import '../domain/repositories/main_player_gateway.dart';
import '../domain/usecases/backspin_deck_usecase.dart';
import '../domain/usecases/brake_deck_usecase.dart';
import '../domain/usecases/load_track_to_deck_usecase.dart';
import '../domain/usecases/pause_deck_usecase.dart';
import '../domain/usecases/pause_main_player_usecase.dart';
import '../domain/usecases/play_deck_usecase.dart';
import '../domain/usecases/release_dj_engine_usecase.dart';
import '../domain/usecases/seek_deck_usecase.dart';
import '../domain/usecases/set_crossfader_usecase.dart';
import '../domain/usecases/set_deck_gain_usecase.dart';
import '../domain/usecases/set_deck_rate_usecase.dart';
import '../domain/usecases/prepare_sfx_usecase.dart';
import '../domain/usecases/clear_deck_loop_usecase.dart';
import '../domain/usecases/get_deck_position_usecase.dart';
import '../domain/usecases/load_hot_cues_usecase.dart';
import '../domain/usecases/set_deck_effect_usecase.dart';
import '../domain/usecases/unload_deck_usecase.dart';
import '../domain/usecases/save_hot_cues_usecase.dart';
import '../domain/usecases/set_deck_filter_usecase.dart';
import '../domain/usecases/set_deck_loop_usecase.dart';
import '../domain/usecases/set_deck_reverse_usecase.dart';
import '../domain/usecases/set_eq_gain_usecase.dart';
import '../domain/usecases/set_eq_kill_usecase.dart';
import '../domain/usecases/set_sfx_volume_usecase.dart';
import '../domain/usecases/stop_sfx_usecase.dart';
import '../domain/usecases/trigger_sfx_pad_usecase.dart';
import '../domain/usecases/set_screen_awake_usecase.dart';
import '../presentation/bloc/dj_meters_cubit.dart';
import '../presentation/bloc/dj_studio_bloc.dart';

void registerDjStudioDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<NativeDjEngineDataSource>(
      NativeDjEngineDataSource.new,
    )
    ..registerLazySingleton<DjEngineRepository>(
      () => DjEngineRepositoryImpl(getIt<NativeDjEngineDataSource>()),
    )
    ..registerLazySingleton<HotCueLocalDataSource>(
      HotCueLocalDataSource.new,
    )
    ..registerLazySingleton<HotCueRepository>(
      () => HotCueRepositoryImpl(
        getIt<HotCueLocalDataSource>(),
        getIt<CurrentUserProvider>(),
      ),
    )
    ..registerLazySingleton<LoadHotCuesUseCase>(
      () => LoadHotCuesUseCase(getIt<HotCueRepository>()),
    )
    ..registerLazySingleton<SaveHotCuesUseCase>(
      () => SaveHotCuesUseCase(getIt<HotCueRepository>()),
    )
    ..registerLazySingleton<MainPlayerGateway>(
      () => MainPlayerGatewayImpl(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<LoadTrackToDeckUseCase>(
      () => LoadTrackToDeckUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<PlayDeckUseCase>(
      () => PlayDeckUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<PauseDeckUseCase>(
      () => PauseDeckUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SeekDeckUseCase>(
      () => SeekDeckUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetDeckGainUseCase>(
      () => SetDeckGainUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetDeckRateUseCase>(
      () => SetDeckRateUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetCrossfaderUseCase>(
      () => SetCrossfaderUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetScreenAwakeUseCase>(
      () => SetScreenAwakeUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<ReleaseDjEngineUseCase>(
      () => ReleaseDjEngineUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<PauseMainPlayerUseCase>(
      () => PauseMainPlayerUseCase(getIt<MainPlayerGateway>()),
    )
    ..registerLazySingleton<SetDeckReverseUseCase>(
      () => SetDeckReverseUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<BrakeDeckUseCase>(
      () => BrakeDeckUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<BackspinDeckUseCase>(
      () => BackspinDeckUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<PrepareSfxUseCase>(
      () => PrepareSfxUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<TriggerSfxPadUseCase>(
      () => TriggerSfxPadUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<StopSfxUseCase>(
      () => StopSfxUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetSfxVolumeUseCase>(
      () => SetSfxVolumeUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetEqGainUseCase>(
      () => SetEqGainUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetEqKillUseCase>(
      () => SetEqKillUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetDeckFilterUseCase>(
      () => SetDeckFilterUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<UnloadDeckUseCase>(
      () => UnloadDeckUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetDeckEffectUseCase>(
      () => SetDeckEffectUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<SetDeckLoopUseCase>(
      () => SetDeckLoopUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<ClearDeckLoopUseCase>(
      () => ClearDeckLoopUseCase(getIt<DjEngineRepository>()),
    )
    ..registerLazySingleton<GetDeckPositionUseCase>(
      () => GetDeckPositionUseCase(getIt<DjEngineRepository>()),
    )
    ..registerFactory<DjMetersCubit>(
      () => DjMetersCubit(getIt<DjEngineRepository>()),
    )
    // Factory, not singleton: every time the workspace opens it gets a
    // fresh bloc, and closing the workspace closes the bloc (which stops
    // the engine and lets the screen sleep again).
    ..registerFactory<DjStudioBloc>(
      () => DjStudioBloc(
        engine: getIt<DjEngineRepository>(),
        mainPlayer: getIt<MainPlayerGateway>(),
        getAllTracks: getIt<GetAllTracksUseCase>(),
        loadTrackToDeck: getIt<LoadTrackToDeckUseCase>(),
        playDeck: getIt<PlayDeckUseCase>(),
        pauseDeck: getIt<PauseDeckUseCase>(),
        seekDeck: getIt<SeekDeckUseCase>(),
        setDeckGain: getIt<SetDeckGainUseCase>(),
        setDeckRate: getIt<SetDeckRateUseCase>(),
        setCrossfader: getIt<SetCrossfaderUseCase>(),
        setScreenAwake: getIt<SetScreenAwakeUseCase>(),
        releaseDjEngine: getIt<ReleaseDjEngineUseCase>(),
        pauseMainPlayer: getIt<PauseMainPlayerUseCase>(),
        setDeckReverse: getIt<SetDeckReverseUseCase>(),
        brakeDeck: getIt<BrakeDeckUseCase>(),
        backspinDeck: getIt<BackspinDeckUseCase>(),
        prepareSfx: getIt<PrepareSfxUseCase>(),
        triggerSfxPad: getIt<TriggerSfxPadUseCase>(),
        stopSfx: getIt<StopSfxUseCase>(),
        setSfxVolume: getIt<SetSfxVolumeUseCase>(),
        setEqGain: getIt<SetEqGainUseCase>(),
        setEqKill: getIt<SetEqKillUseCase>(),
        setDeckFilter: getIt<SetDeckFilterUseCase>(),
        setDeckEffect: getIt<SetDeckEffectUseCase>(),
        unloadDeck: getIt<UnloadDeckUseCase>(),
        loadHotCues: getIt<LoadHotCuesUseCase>(),
        saveHotCues: getIt<SaveHotCuesUseCase>(),
        setDeckLoop: getIt<SetDeckLoopUseCase>(),
        clearDeckLoop: getIt<ClearDeckLoopUseCase>(),
        getDeckPosition: getIt<GetDeckPositionUseCase>(),
      ),
    );
}
