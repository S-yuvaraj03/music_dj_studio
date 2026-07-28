import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/usecases/record_track_played_usecase.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_progress.dart';
import 'package:music_dj_studio/features/player/domain/entities/playback_status.dart';
import 'package:music_dj_studio/features/player/domain/entities/player_queue.dart';
import 'package:music_dj_studio/features/player/domain/entities/repeat_mode.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';
import 'package:music_dj_studio/features/player/domain/usecases/add_bookmark_usecase.dart';
import 'package:music_dj_studio/features/player/domain/usecases/add_to_queue_usecase.dart';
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
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  PlayerBloc({
    required PlayerRepository repository,
    required PlayQueueUseCase playQueue,
    required PauseUseCase pause,
    required ResumeUseCase resume,
    required SeekUseCase seek,
    required SkipToNextUseCase skipToNext,
    required SkipToPreviousUseCase skipToPrevious,
    required SetShuffleEnabledUseCase setShuffleEnabled,
    required SetRepeatModeUseCase setRepeatMode,
    required SetPlaybackSpeedUseCase setPlaybackSpeed,
    required SetSleepTimerUseCase setSleepTimer,
    required AddBookmarkUseCase addBookmark,
    required RecordTrackPlayedUseCase recordTrackPlayed,
    required ReorderQueueItemUseCase reorderQueueItem,
    required AddToQueueUseCase addToQueue,
  })  : _repository = repository,
        _playQueue = playQueue,
        _pause = pause,
        _resume = resume,
        _seek = seek,
        _skipToNext = skipToNext,
        _skipToPrevious = skipToPrevious,
        _setShuffleEnabled = setShuffleEnabled,
        _setRepeatMode = setRepeatMode,
        _setPlaybackSpeed = setPlaybackSpeed,
        _setSleepTimer = setSleepTimer,
        _addBookmark = addBookmark,
        _recordTrackPlayed = recordTrackPlayed,
        _reorderQueueItem = reorderQueueItem,
        _addToQueue = addToQueue,
        super(const PlayerState()) {
    on<PlayerStreamsSubscribed>(_onStreamsSubscribed);
    on<PlayerQueueRequested>(_onQueueRequested);
    on<PlayerPlayPauseToggled>(_onPlayPauseToggled);
    on<PlayerSeekRequested>(_onSeekRequested);
    on<PlayerSkipNextRequested>(_onSkipNextRequested);
    on<PlayerSkipPreviousRequested>(_onSkipPreviousRequested);
    on<PlayerShuffleToggled>(_onShuffleToggled);
    on<PlayerRepeatModeCycled>(_onRepeatModeCycled);
    on<PlayerSpeedChanged>(_onSpeedChanged);
    on<PlayerSleepTimerSet>(_onSleepTimerSet);
    on<PlayerBookmarkAdded>(_onBookmarkAdded);
    on<PlayerQueueItemReordered>(_onQueueItemReordered);
    on<PlayerTrackAddedToQueue>(_onTrackAddedToQueue);
    on<PlayerStatusChanged>(_onStatusChanged);
    on<PlayerProgressChanged>(_onProgressChanged);
    on<PlayerQueueChanged>(_onQueueChanged);
  }

  final PlayerRepository _repository;
  final PlayQueueUseCase _playQueue;
  final PauseUseCase _pause;
  final ResumeUseCase _resume;
  final SeekUseCase _seek;
  final SkipToNextUseCase _skipToNext;
  final SkipToPreviousUseCase _skipToPrevious;
  final SetShuffleEnabledUseCase _setShuffleEnabled;
  final SetRepeatModeUseCase _setRepeatMode;
  final SetPlaybackSpeedUseCase _setPlaybackSpeed;
  final SetSleepTimerUseCase _setSleepTimer;
  final AddBookmarkUseCase _addBookmark;
  final RecordTrackPlayedUseCase _recordTrackPlayed;
  final ReorderQueueItemUseCase _reorderQueueItem;
  final AddToQueueUseCase _addToQueue;

  StreamSubscription<PlaybackStatus>? _statusSub;
  StreamSubscription<PlaybackProgress>? _progressSub;
  StreamSubscription<PlayerQueue>? _queueSub;

  /// Guards against recording the same track's play twice if the queue
  /// stream emits more than once for the same current index.
  String? _lastRecordedTrackId;

  Future<void> _onStreamsSubscribed(
    PlayerStreamsSubscribed event,
    Emitter<PlayerState> emit,
  ) async {
    // Bridge each repository stream into an internal event rather than
    // calling `emit` from within the subscription callback directly -
    // keeps every state change flowing through the same event pipeline,
    // avoiding "emit after handler completed" errors.
    _statusSub ??= _repository.statusStream.listen(
      (PlaybackStatus s) => add(PlayerStatusChanged(s)),
    );
    _progressSub ??= _repository.progressStream.listen(
      (PlaybackProgress p) => add(PlayerProgressChanged(p)),
    );
    _queueSub ??= _repository.queueStream.listen(
      (PlayerQueue q) => add(PlayerQueueChanged(q)),
    );
  }

  Future<void> _onQueueRequested(
    PlayerQueueRequested event,
    Emitter<PlayerState> emit,
  ) async {
    // Previously this discarded the Result entirely - a failed
    // playQueue() (e.g. a native channel error) would silently do
    // nothing, which is exactly why "tap a song, nothing plays, no
    // error" was possible. Now the failure is visible in state instead
    // of disappearing.
    final Result<void> result = await _playQueue(
      PlayQueueParams(tracks: event.tracks, startIndex: event.startIndex),
    );
    if (result case Error<void>(:final failure)) {
      emit(state.copyWith(lastFailure: failure));
    }
  }

  Future<void> _onPlayPauseToggled(
    PlayerPlayPauseToggled event,
    Emitter<PlayerState> emit,
  ) async {
    if (state.isPlaying) {
      await _pause(const NoParams());
    } else {
      await _resume(const NoParams());
    }
  }

  Future<void> _onSeekRequested(
    PlayerSeekRequested event,
    Emitter<PlayerState> emit,
  ) async {
    await _seek(SeekParams(event.positionMs));
  }

  Future<void> _onSkipNextRequested(
    PlayerSkipNextRequested event,
    Emitter<PlayerState> emit,
  ) async {
    await _skipToNext(const NoParams());
  }

  Future<void> _onSkipPreviousRequested(
    PlayerSkipPreviousRequested event,
    Emitter<PlayerState> emit,
  ) async {
    await _skipToPrevious(const NoParams());
  }

  Future<void> _onShuffleToggled(
    PlayerShuffleToggled event,
    Emitter<PlayerState> emit,
  ) async {
    await _setShuffleEnabled(
      SetShuffleEnabledParams(!state.queue.shuffleEnabled),
    );
  }

  Future<void> _onRepeatModeCycled(
    PlayerRepeatModeCycled event,
    Emitter<PlayerState> emit,
  ) async {
    final RepeatMode next = switch (state.queue.repeatMode) {
      RepeatMode.off => RepeatMode.repeatAll,
      RepeatMode.repeatAll => RepeatMode.repeatOne,
      RepeatMode.repeatOne => RepeatMode.off,
    };
    await _setRepeatMode(SetRepeatModeParams(next));
  }

  Future<void> _onSpeedChanged(
    PlayerSpeedChanged event,
    Emitter<PlayerState> emit,
  ) async {
    final Result<void> result = await _setPlaybackSpeed(
      SetPlaybackSpeedParams(event.speed),
    );
    if (result.isSuccess) {
      emit(state.copyWith(playbackSpeed: event.speed));
    }
  }

  Future<void> _onSleepTimerSet(
    PlayerSleepTimerSet event,
    Emitter<PlayerState> emit,
  ) async {
    await _setSleepTimer(SetSleepTimerParams(event.duration));
    emit(
      state.copyWith(
        sleepTimerEndAt: event.duration == null
            ? null
            : DateTime.now().add(event.duration!),
        clearSleepTimer: event.duration == null,
      ),
    );
  }

  Future<void> _onBookmarkAdded(
    PlayerBookmarkAdded event,
    Emitter<PlayerState> emit,
  ) async {
    final Track? current = state.queue.currentTrack;
    if (current == null) return;
    await _addBookmark(
      AddBookmarkParams(trackId: current.id, label: event.label),
    );
  }

  Future<void> _onQueueItemReordered(
    PlayerQueueItemReordered event,
    Emitter<PlayerState> emit,
  ) async {
    await _reorderQueueItem(
      ReorderQueueItemParams(
        fromIndex: event.fromIndex,
        toIndex: event.toIndex,
      ),
    );
  }

  Future<void> _onTrackAddedToQueue(
    PlayerTrackAddedToQueue event,
    Emitter<PlayerState> emit,
  ) async {
    await _addToQueue(AddToQueueParams(event.track));
  }

  void _onStatusChanged(PlayerStatusChanged event, Emitter<PlayerState> emit) {
    emit(state.copyWith(status: event.status));
  }

  void _onProgressChanged(
    PlayerProgressChanged event,
    Emitter<PlayerState> emit,
  ) {
    emit(state.copyWith(progress: event.progress));
  }

  void _onQueueChanged(PlayerQueueChanged event, Emitter<PlayerState> emit) {
    emit(state.copyWith(queue: event.queue));

    // Record a play the moment a *new* track becomes current - this is
    // the real trigger replacing Day 6's tap-to-simulate-play stand-in.
    final Track? current = event.queue.currentTrack;
    if (current != null && current.id != _lastRecordedTrackId) {
      _lastRecordedTrackId = current.id;
      _recordTrackPlayed(RecordTrackPlayedParams(current.id));
    }
  }

  @override
  Future<void> close() async {
    await _statusSub?.cancel();
    await _progressSub?.cancel();
    await _queueSub?.cancel();
    return super.close();
  }
}
