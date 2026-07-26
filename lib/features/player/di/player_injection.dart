import 'package:get_it/get_it.dart';
import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/library/domain/usecases/record_track_played_usecase.dart';
import 'package:music_dj_studio/features/player/data/datasources/bookmark_local_datasource.dart';
import 'package:music_dj_studio/features/player/data/datasources/native_player_datasource.dart';
import 'package:music_dj_studio/features/player/data/repositories/player_repository_impl.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';
import 'package:music_dj_studio/features/player/domain/usecases/add_bookmark_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/add_to_queue_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/delete_bookmark_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/get_bookmarks_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/pause_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/play_queue_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/reorder_queue_item_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/resume_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/seek_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/set_playback_speed_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/set_repeat_mode_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/set_shuffle_enabled_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/set_sleep_timer_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/skip_to_next_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/skip_to_previous_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/stop_playback_usecase.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';

void registerPlayerDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<NativePlayerDataSource>(NativePlayerDataSource.new)
    ..registerLazySingleton<BookmarkLocalDataSource>(
      BookmarkLocalDataSource.new,
    )
    ..registerLazySingleton<PlayerRepository>(
      () => PlayerRepositoryImpl(
        getIt<NativePlayerDataSource>(),
        getIt<BookmarkLocalDataSource>(),
        getIt<CurrentUserProvider>(),
      ),
    )
    ..registerLazySingleton<PlayQueueUseCase>(
      () => PlayQueueUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<PauseUseCase>(
      () => PauseUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<ResumeUseCase>(
      () => ResumeUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<StopPlaybackUseCase>(
      () => StopPlaybackUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<SeekUseCase>(
      () => SeekUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<SkipToNextUseCase>(
      () => SkipToNextUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<SkipToPreviousUseCase>(
      () => SkipToPreviousUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<SetShuffleEnabledUseCase>(
      () => SetShuffleEnabledUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<SetRepeatModeUseCase>(
      () => SetRepeatModeUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<SetPlaybackSpeedUseCase>(
      () => SetPlaybackSpeedUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<SetSleepTimerUseCase>(
      () => SetSleepTimerUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<AddBookmarkUseCase>(
      () => AddBookmarkUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<GetBookmarksUseCase>(
      () => GetBookmarksUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<DeleteBookmarkUseCase>(
      () => DeleteBookmarkUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<ReorderQueueItemUseCase>(
      () => ReorderQueueItemUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<AddToQueueUseCase>(
      () => AddToQueueUseCase(getIt<PlayerRepository>()),
    )
    ..registerLazySingleton<PlayerBloc>(
      // Singleton (not factory) - the player must survive navigation
      // across the whole app; a single PlayerBloc instance backs both
      // the persistent MiniPlayer and the full PlayerScreen.
      () => PlayerBloc(
        repository: getIt<PlayerRepository>(),
        playQueue: getIt<PlayQueueUseCase>(),
        pause: getIt<PauseUseCase>(),
        resume: getIt<ResumeUseCase>(),
        seek: getIt<SeekUseCase>(),
        skipToNext: getIt<SkipToNextUseCase>(),
        skipToPrevious: getIt<SkipToPreviousUseCase>(),
        setShuffleEnabled: getIt<SetShuffleEnabledUseCase>(),
        setRepeatMode: getIt<SetRepeatModeUseCase>(),
        setPlaybackSpeed: getIt<SetPlaybackSpeedUseCase>(),
        setSleepTimer: getIt<SetSleepTimerUseCase>(),
        addBookmark: getIt<AddBookmarkUseCase>(),
        recordTrackPlayed: getIt<RecordTrackPlayedUseCase>(),
        reorderQueueItem: getIt<ReorderQueueItemUseCase>(),
        addToQueue: getIt<AddToQueueUseCase>(),
      ),
    );
}
