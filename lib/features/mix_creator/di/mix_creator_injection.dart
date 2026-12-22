import 'package:get_it/get_it.dart';

import '../../library/domain/usecases/get_all_tracks_usecase.dart';
import '../data/datasources/native_mix_creator_datasource.dart';
import '../data/repositories/mix_creator_repository_impl.dart';
import '../domain/repositories/mix_creator_repository.dart';
import '../domain/usecases/cancel_mix_usecase.dart';
import '../domain/usecases/start_mix_usecase.dart';
import '../domain/usecases/watch_mix_progress_usecase.dart';
import '../presentation/bloc/mix_creator_bloc.dart';

void registerMixCreatorDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<NativeMixCreatorDataSource>(
      NativeMixCreatorDataSource.new,
    )
    ..registerLazySingleton<MixCreatorRepository>(
      () => MixCreatorRepositoryImpl(getIt<NativeMixCreatorDataSource>()),
    )
    ..registerLazySingleton<StartMixUseCase>(
      () => StartMixUseCase(getIt<MixCreatorRepository>()),
    )
    ..registerLazySingleton<CancelMixUseCase>(
      () => CancelMixUseCase(getIt<MixCreatorRepository>()),
    )
    ..registerLazySingleton<WatchMixProgressUseCase>(
      () => WatchMixProgressUseCase(getIt<MixCreatorRepository>()),
    )
    ..registerFactory<MixCreatorBloc>(
      () => MixCreatorBloc(
        getAllTracks: getIt<GetAllTracksUseCase>(),
        startMix: getIt<StartMixUseCase>(),
        cancelMix: getIt<CancelMixUseCase>(),
        watchProgress: getIt<WatchMixProgressUseCase>(),
      ),
    );
}
