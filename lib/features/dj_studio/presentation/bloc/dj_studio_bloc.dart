import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../../../library/domain/usecases/get_all_tracks_usecase.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/dj_deck_state.dart';
import '../../domain/repositories/dj_engine_repository.dart';
import '../../domain/repositories/main_player_gateway.dart';
import '../../domain/usecases/load_track_to_deck_usecase.dart';
import '../../domain/usecases/pause_deck_usecase.dart';
import '../../domain/usecases/pause_main_player_usecase.dart';
import '../../domain/usecases/play_deck_usecase.dart';
import '../../domain/usecases/release_dj_engine_usecase.dart';
import '../../domain/usecases/seek_deck_usecase.dart';
import '../../domain/usecases/set_crossfader_usecase.dart';
import '../../domain/usecases/set_deck_gain_usecase.dart';
import '../../domain/usecases/set_deck_rate_usecase.dart';
import '../../domain/usecases/set_screen_awake_usecase.dart';
import 'dj_studio_event.dart';
import 'dj_studio_state.dart';

class DjStudioBloc extends Bloc<DjStudioEvent, DjStudioState> {
  DjStudioBloc({
    required DjEngineRepository engine,
    required MainPlayerGateway mainPlayer,
    required GetAllTracksUseCase getAllTracks,
    required LoadTrackToDeckUseCase loadTrackToDeck,
    required PlayDeckUseCase playDeck,
    required PauseDeckUseCase pauseDeck,
    required SeekDeckUseCase seekDeck,
    required SetDeckGainUseCase setDeckGain,
    required SetDeckRateUseCase setDeckRate,
    required SetCrossfaderUseCase setCrossfader,
    required SetScreenAwakeUseCase setScreenAwake,
    required ReleaseDjEngineUseCase releaseDjEngine,
    required PauseMainPlayerUseCase pauseMainPlayer,
  })  : _engine = engine,
        _mainPlayer = mainPlayer,
        _getAllTracks = getAllTracks,
        _loadTrackToDeck = loadTrackToDeck,
        _playDeck = playDeck,
        _pauseDeck = pauseDeck,
        _seekDeck = seekDeck,
        _setDeckGain = setDeckGain,
        _setDeckRate = setDeckRate,
        _setCrossfader = setCrossfader,
        _setScreenAwake = setScreenAwake,
        _releaseDjEngine = releaseDjEngine,
        _pauseMainPlayer = pauseMainPlayer,
        super(const DjStudioState()) {
    on<DjStudioStarted>(_onStarted);
    on<DjTrackLoadRequested>(_onTrackLoadRequested);
    on<DjPlayPauseToggled>(_onPlayPauseToggled);
    on<DjSeekRequested>(_onSeekRequested);
    on<DjDeckGainChanged>(_onDeckGainChanged);
    on<DjDeckRateChanged>(_onDeckRateChanged);
    on<DjCrossfaderMoved>(_onCrossfaderMoved);
    on<DjCrossfaderCurveChanged>(_onCrossfaderCurveChanged);
    on<DjFailureAcknowledged>(_onFailureAcknowledged);
    on<DjDeckStatesReceived>(_onDeckStatesReceived);
    on<DjMainPlayerStarted>(_onMainPlayerStarted);
    on<DjEngineStreamFailed>(_onEngineStreamFailed);
  }

  final DjEngineRepository _engine;
  final MainPlayerGateway _mainPlayer;
  final GetAllTracksUseCase _getAllTracks;
  final LoadTrackToDeckUseCase _loadTrackToDeck;
  final PlayDeckUseCase _playDeck;
  final PauseDeckUseCase _pauseDeck;
  final SeekDeckUseCase _seekDeck;
  final SetDeckGainUseCase _setDeckGain;
  final SetDeckRateUseCase _setDeckRate;
  final SetCrossfaderUseCase _setCrossfader;
  final SetScreenAwakeUseCase _setScreenAwake;
  final ReleaseDjEngineUseCase _releaseDjEngine;
  final PauseMainPlayerUseCase _pauseMainPlayer;

  StreamSubscription<List<DjDeckState>>? _statesSub;
  StreamSubscription<bool>? _mainPlayingSub;
  bool _isMainPlaying = false;

  Future<void> _onStarted(
    DjStudioStarted event,
    Emitter<DjStudioState> emit,
  ) async {
    _statesSub ??= _engine.deckStates.listen(
      (List<DjDeckState> states) => add(DjDeckStatesReceived(states)),
      onError: (Object error) => add(DjEngineStreamFailed(error)),
    );
    _mainPlayingSub ??= _mainPlayer.isPlaying.listen((bool playing) {
      _isMainPlaying = playing;
      if (playing) add(const DjMainPlayerStarted());
    });

    // Bring the engine in line with what the screen shows: a previous
    // workspace session may have left speeds, volumes or the crossfader
    // behind in the native engine. The crossfader goes first - if the
    // engine cannot even answer that, it is unavailable on this platform.
    final Result<void> crossfader = await _setCrossfader(
      SetCrossfaderParams(
        position: state.crossfaderPosition,
        curve: state.curve,
      ),
    );
    if (crossfader case Error<void>(:final failure)) {
      emit(state.copyWith(isEngineAvailable: false, failure: failure));
      return;
    }
    for (final DeckId deck in DeckId.values) {
      _emitIfFailed(
        await _setDeckGain(
          SetDeckGainParams(deck: deck, gain: state.deck(deck).channelGain),
        ),
        emit,
      );
      _emitIfFailed(
        await _setDeckRate(
          SetDeckRateParams(deck: deck, rate: state.deck(deck).rate),
        ),
        emit,
      );
    }
    _emitIfFailed(
      await _setScreenAwake(const SetScreenAwakeParams(awake: true)),
      emit,
    );

    final Result<List<Track>> tracks = await _getAllTracks(const NoParams());
    switch (tracks) {
      case Success<List<Track>>(:final data):
        emit(state.copyWith(availableTracks: data));
      case Error<List<Track>>(:final failure):
        emit(state.copyWith(failure: failure));
    }
  }

  Future<void> _onTrackLoadRequested(
    DjTrackLoadRequested event,
    Emitter<DjStudioState> emit,
  ) async {
    emit(
      state.withDeck(
        event.deck,
        state.deck(event.deck).copyWith(isLoading: true),
      ),
    );
    await _yieldMainPlayer(emit);

    final Result<void> result = await _loadTrackToDeck(
      LoadTrackToDeckParams(deck: event.deck, track: event.track),
    );
    switch (result) {
      case Success<void>():
        emit(
          state.withDeck(
            event.deck,
            state
                .deck(event.deck)
                .copyWith(track: event.track, isLoading: false),
          ),
        );
      case Error<void>(:final failure):
        emit(
          state
              .withDeck(
                event.deck,
                state.deck(event.deck).copyWith(isLoading: false),
              )
              .copyWith(failure: failure),
        );
    }
  }

  Future<void> _onPlayPauseToggled(
    DjPlayPauseToggled event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    if (!deck.hasTrack) return;

    final Result<void> result;
    if (deck.isPlaying) {
      result = await _pauseDeck(PauseDeckParams(deck: event.deck));
    } else {
      await _yieldMainPlayer(emit);
      result = await _playDeck(PlayDeckParams(deck: event.deck));
    }
    _emitIfFailed(result, emit);
  }

  Future<void> _onSeekRequested(
    DjSeekRequested event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    final DjDeckState? engineState = deck.engine;
    if (engineState == null) return;

    // Optimistic: show the new position at once instead of snapping back
    // to the old one until the engine's next state update arrives.
    emit(
      state.withDeck(
        event.deck,
        deck.copyWith(
          engine: DjDeckState(
            deckIndex: engineState.deckIndex,
            position: event.position,
            duration: engineState.duration,
            isPlaying: engineState.isPlaying,
          ),
        ),
      ),
    );
    _emitIfFailed(
      await _seekDeck(
        SeekDeckParams(deck: event.deck, position: event.position),
      ),
      emit,
    );
  }

  Future<void> _onDeckGainChanged(
    DjDeckGainChanged event,
    Emitter<DjStudioState> emit,
  ) async {
    emit(
      state.withDeck(
        event.deck,
        state.deck(event.deck).copyWith(channelGain: event.gain),
      ),
    );
    _emitIfFailed(
      await _setDeckGain(
        SetDeckGainParams(deck: event.deck, gain: event.gain),
      ),
      emit,
    );
  }

  Future<void> _onDeckRateChanged(
    DjDeckRateChanged event,
    Emitter<DjStudioState> emit,
  ) async {
    emit(
      state.withDeck(
        event.deck,
        state.deck(event.deck).copyWith(rate: event.rate),
      ),
    );
    _emitIfFailed(
      await _setDeckRate(
        SetDeckRateParams(deck: event.deck, rate: event.rate),
      ),
      emit,
    );
  }

  Future<void> _onCrossfaderMoved(
    DjCrossfaderMoved event,
    Emitter<DjStudioState> emit,
  ) async {
    emit(state.copyWith(crossfaderPosition: event.position));
    await _applyCrossfader(emit);
  }

  Future<void> _onCrossfaderCurveChanged(
    DjCrossfaderCurveChanged event,
    Emitter<DjStudioState> emit,
  ) async {
    emit(state.copyWith(curve: event.curve));
    await _applyCrossfader(emit);
  }

  void _onFailureAcknowledged(
    DjFailureAcknowledged event,
    Emitter<DjStudioState> emit,
  ) {
    emit(state.copyWith(clearFailure: true));
  }

  void _onDeckStatesReceived(
    DjDeckStatesReceived event,
    Emitter<DjStudioState> emit,
  ) {
    DjStudioState next = state;
    for (final DjDeckState reported in event.states) {
      if (reported.deckIndex < 0 || reported.deckIndex >= DeckId.values.length) {
        continue;
      }
      final DeckId id = DeckId.values[reported.deckIndex];
      next = next.withDeck(id, next.deck(id).copyWith(engine: reported));
    }
    emit(next);
  }

  /// The main player started (headset button, notification...): the
  /// decks give way to it.
  Future<void> _onMainPlayerStarted(
    DjMainPlayerStarted event,
    Emitter<DjStudioState> emit,
  ) async {
    for (final DeckId id in DeckId.values) {
      if (state.deck(id).isPlaying) {
        _emitIfFailed(await _pauseDeck(PauseDeckParams(deck: id)), emit);
      }
    }
  }

  void _onEngineStreamFailed(
    DjEngineStreamFailed event,
    Emitter<DjStudioState> emit,
  ) {
    // The state stream has no handler: the native DJ engine does not
    // exist on this platform.
    emit(state.copyWith(isEngineAvailable: false));
  }

  Future<void> _applyCrossfader(Emitter<DjStudioState> emit) async {
    _emitIfFailed(
      await _setCrossfader(
        SetCrossfaderParams(
          position: state.crossfaderPosition,
          curve: state.curve,
        ),
      ),
      emit,
    );
  }

  /// A deck is about to start: if the main player is playing, pause it
  /// first so the two never play over each other.
  Future<void> _yieldMainPlayer(Emitter<DjStudioState> emit) async {
    if (!_isMainPlaying) return;
    _emitIfFailed(await _pauseMainPlayer(const NoParams()), emit);
  }

  void _emitIfFailed(Result<void> result, Emitter<DjStudioState> emit) {
    if (result case Error<void>(:final failure)) {
      emit(state.copyWith(failure: failure));
    }
  }

  @override
  Future<void> close() async {
    await _statesSub?.cancel();
    await _mainPlayingSub?.cancel();
    // Results are ignored on purpose: the workspace is already gone, so
    // there is no screen left that could show an error.
    await _releaseDjEngine(const NoParams());
    await _setScreenAwake(const SetScreenAwakeParams(awake: false));
    return super.close();
  }
}
