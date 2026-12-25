import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../../../library/domain/usecases/get_all_tracks_usecase.dart';
import '../../domain/entities/mix_limits.dart';
import '../../domain/entities/mix_progress.dart';
import '../../domain/entities/mix_song.dart';
import '../../domain/usecases/cancel_mix_usecase.dart';
import '../../domain/usecases/start_mix_usecase.dart';
import '../../domain/usecases/watch_mix_progress_usecase.dart';
import 'mix_creator_event.dart';
import 'mix_creator_state.dart';

class MixCreatorBloc extends Bloc<MixCreatorEvent, MixCreatorState> {
  MixCreatorBloc({
    required GetAllTracksUseCase getAllTracks,
    required StartMixUseCase startMix,
    required CancelMixUseCase cancelMix,
    required WatchMixProgressUseCase watchProgress,
  })  : _getAllTracks = getAllTracks,
        _startMix = startMix,
        _cancelMix = cancelMix,
        _watchProgress = watchProgress,
        super(const MixCreatorState()) {
    on<MixCreatorStarted>(_onStarted);
    on<MixSongAdded>(_onSongAdded);
    on<MixSongRemoved>(_onSongRemoved);
    on<MixSongMovedUp>(_onSongMovedUp);
    on<MixSongMovedDown>(_onSongMovedDown);
    on<MixSongTrimmed>(_onSongTrimmed);
    on<MixSongTrimCleared>(_onSongTrimCleared);
    on<MixStyleChanged>(_onStyleChanged);
    on<MixNormalizeChanged>(_onNormalizeChanged);
    on<MixAutoTrimChanged>(_onAutoTrimChanged);
    on<MixLengthChanged>(_onLengthChanged);
    on<MixBeatMatchChanged>(_onBeatMatchChanged);
    on<MixCreatePressed>(_onCreatePressed);
    on<MixCancelPressed>(_onCancelPressed);
    on<MixProgressReceived>(_onProgressReceived);
    on<MixReturnedToEditing>(_onReturnedToEditing);
  }

  final GetAllTracksUseCase _getAllTracks;
  final StartMixUseCase _startMix;
  final CancelMixUseCase _cancelMix;
  final WatchMixProgressUseCase _watchProgress;

  StreamSubscription<MixProgress>? _progressSubscription;

  Future<void> _onStarted(
    MixCreatorStarted event,
    Emitter<MixCreatorState> emit,
  ) async {
    await _progressSubscription?.cancel();
    _progressSubscription = _watchProgress().listen(
      (MixProgress progress) => add(MixProgressReceived(progress)),
      // No native mixer on this platform: starting a mix says so itself.
      onError: (Object _) {},
    );
    final Result<List<Track>> tracks = await _getAllTracks(const NoParams());
    if (tracks case Success<List<Track>>(:final data)) {
      emit(state.copyWith(availableTracks: data));
    }
  }

  void _onSongAdded(MixSongAdded event, Emitter<MixCreatorState> emit) {
    if (!state.canAddSong) return;
    if (state.songs.any((MixSong s) => s.track.id == event.track.id)) return;
    emit(
      state.copyWith(
        songs: <MixSong>[...state.songs, MixSong(track: event.track)],
      ),
    );
  }

  void _onSongRemoved(MixSongRemoved event, Emitter<MixCreatorState> emit) {
    if (state.phase != MixPhase.editing) return;
    if (event.index < 0 || event.index >= state.songs.length) return;
    final List<MixSong> songs = <MixSong>[...state.songs]..removeAt(event.index);
    emit(state.copyWith(songs: songs));
  }

  void _onSongMovedUp(MixSongMovedUp event, Emitter<MixCreatorState> emit) =>
      _swap(event.index, event.index - 1, emit);

  void _onSongMovedDown(
    MixSongMovedDown event,
    Emitter<MixCreatorState> emit,
  ) =>
      _swap(event.index, event.index + 1, emit);

  void _swap(int from, int to, Emitter<MixCreatorState> emit) {
    if (state.phase != MixPhase.editing) return;
    final int last = state.songs.length - 1;
    if (from < 0 || from > last || to < 0 || to > last) return;
    final List<MixSong> songs = <MixSong>[...state.songs];
    final MixSong moved = songs[from];
    songs[from] = songs[to];
    songs[to] = moved;
    emit(state.copyWith(songs: songs));
  }

  void _onSongTrimmed(MixSongTrimmed event, Emitter<MixCreatorState> emit) {
    if (state.phase != MixPhase.editing) return;
    if (event.index < 0 || event.index >= state.songs.length) return;
    final MixSong song = state.songs[event.index];
    final double length = song.durationSeconds;
    final double start = event.start.clamp(0.0, length);
    final double end = event.end.clamp(0.0, length);
    // Too little left, or practically the whole song: not a trim.
    final bool usable = end - start >= MixLimits.minPartSeconds;
    final bool wholeSong = start <= 0.5 && end >= length - 0.5;
    final List<MixSong> songs = <MixSong>[...state.songs];
    songs[event.index] = usable && !wholeSong
        ? song.withTrim(start: start, end: end)
        : song.withoutTrim();
    emit(state.copyWith(songs: songs));
  }

  void _onSongTrimCleared(
    MixSongTrimCleared event,
    Emitter<MixCreatorState> emit,
  ) {
    if (state.phase != MixPhase.editing) return;
    if (event.index < 0 || event.index >= state.songs.length) return;
    final List<MixSong> songs = <MixSong>[...state.songs];
    songs[event.index] = songs[event.index].withoutTrim();
    emit(state.copyWith(songs: songs));
  }

  void _onNormalizeChanged(
    MixNormalizeChanged event,
    Emitter<MixCreatorState> emit,
  ) {
    if (state.phase != MixPhase.editing) return;
    emit(
      state.copyWith(
        settings: state.settings.copyWith(normalizeLoudness: event.enabled),
      ),
    );
  }

  void _onAutoTrimChanged(
    MixAutoTrimChanged event,
    Emitter<MixCreatorState> emit,
  ) {
    if (state.phase != MixPhase.editing) return;
    emit(
      state.copyWith(settings: state.settings.copyWith(autoTrim: event.enabled)),
    );
  }

  void _onStyleChanged(MixStyleChanged event, Emitter<MixCreatorState> emit) {
    if (state.phase != MixPhase.editing) return;
    emit(state.copyWith(settings: state.settings.copyWith(style: event.style)));
  }

  void _onLengthChanged(
    MixLengthChanged event,
    Emitter<MixCreatorState> emit,
  ) {
    if (state.phase != MixPhase.editing) return;
    final double seconds = event.seconds.clamp(
      MixLimits.minTransitionSeconds,
      MixLimits.maxTransitionSeconds,
    );
    emit(
      state.copyWith(
        settings: state.settings.copyWith(transitionSeconds: seconds),
      ),
    );
  }

  void _onBeatMatchChanged(
    MixBeatMatchChanged event,
    Emitter<MixCreatorState> emit,
  ) {
    if (state.phase != MixPhase.editing) return;
    emit(
      state.copyWith(
        settings: state.settings.copyWith(beatMatch: event.enabled),
      ),
    );
  }

  Future<void> _onCreatePressed(
    MixCreatePressed event,
    Emitter<MixCreatorState> emit,
  ) async {
    if (!state.canCreate) return;
    emit(
      state.copyWith(
        phase: MixPhase.working,
        progress: const MixProgress(
          stage: MixStage.analyzing,
          fraction: 0,
          detail: 'Getting ready',
        ),
      ),
    );
    final Result<void> started = await _startMix(
      StartMixParams(songs: state.songs, settings: state.settings),
    );
    if (started case Error<void>(:final failure)) {
      emit(state.copyWith(phase: MixPhase.failed, message: failure.message));
    }
  }

  Future<void> _onCancelPressed(
    MixCancelPressed event,
    Emitter<MixCreatorState> emit,
  ) async {
    if (state.phase != MixPhase.working) return;
    // The native side answers with a "cancelled" update, which brings the
    // screen back to choosing songs.
    await _cancelMix(const NoParams());
  }

  void _onProgressReceived(
    MixProgressReceived event,
    Emitter<MixCreatorState> emit,
  ) {
    if (state.phase != MixPhase.working) return;
    final MixProgress progress = event.progress;
    switch (progress.stage) {
      case MixStage.done:
        emit(
          state.copyWith(
            phase: MixPhase.done,
            progress: progress,
            result: progress.result,
          ),
        );
      case MixStage.failed:
        emit(
          state.copyWith(
            phase: MixPhase.failed,
            progress: progress,
            message: progress.message ?? 'The mix could not be made.',
          ),
        );
      case MixStage.cancelled:
        emit(state.backToEditing(clearSongs: false));
      case MixStage.analyzing:
      case MixStage.rendering:
      case MixStage.saving:
        emit(state.copyWith(progress: progress));
    }
  }

  void _onReturnedToEditing(
    MixReturnedToEditing event,
    Emitter<MixCreatorState> emit,
  ) {
    switch (state.phase) {
      case MixPhase.done:
        emit(state.backToEditing(clearSongs: true));
      case MixPhase.failed:
        emit(state.backToEditing(clearSongs: false));
      case MixPhase.editing:
      case MixPhase.working:
        break;
    }
  }

  @override
  Future<void> close() async {
    await _progressSubscription?.cancel();
    if (state.phase == MixPhase.working) {
      // Leaving the screen stops the mix: nobody is left to hear about it.
      unawaited(_cancelMix(const NoParams()));
    }
    return super.close();
  }
}
