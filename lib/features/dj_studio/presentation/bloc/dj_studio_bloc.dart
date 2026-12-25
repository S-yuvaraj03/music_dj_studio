import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../../../library/domain/usecases/get_all_tracks_usecase.dart';
import '../../domain/entities/deck_effect.dart';
import '../../domain/entities/beat_grid.dart';
import '../../domain/entities/deck_id.dart';
import '../../domain/entities/hot_cues.dart';
import '../../domain/entities/deck_page.dart';
import '../../domain/entities/dj_limits.dart';
import '../../domain/entities/eq_band.dart';
import '../../domain/entities/eq_settings.dart';
import '../../domain/entities/dj_deck_state.dart';
import '../../domain/entities/track_analysis.dart';
import '../../domain/repositories/dj_engine_repository.dart';
import '../../domain/repositories/main_player_gateway.dart';
import '../../domain/usecases/backspin_deck_usecase.dart';
import '../../domain/usecases/brake_deck_usecase.dart';
import '../../domain/usecases/load_track_to_deck_usecase.dart';
import '../../domain/usecases/pause_deck_usecase.dart';
import '../../domain/usecases/pause_main_player_usecase.dart';
import '../../domain/usecases/play_deck_usecase.dart';
import '../../domain/usecases/release_dj_engine_usecase.dart';
import '../../domain/usecases/seek_deck_usecase.dart';
import '../../domain/usecases/set_crossfader_usecase.dart';
import '../../domain/usecases/set_deck_gain_usecase.dart';
import '../../domain/usecases/set_deck_rate_usecase.dart';
import '../../domain/usecases/prepare_sfx_usecase.dart';
import '../../domain/usecases/clear_deck_loop_usecase.dart';
import '../../domain/usecases/get_deck_position_usecase.dart';
import '../../domain/usecases/load_hot_cues_usecase.dart';
import '../../domain/usecases/set_deck_effect_usecase.dart';
import '../../domain/usecases/unload_deck_usecase.dart';
import '../../domain/usecases/save_hot_cues_usecase.dart';
import '../../domain/usecases/set_deck_filter_usecase.dart';
import '../../domain/usecases/set_deck_loop_usecase.dart';
import '../../domain/usecases/set_deck_reverse_usecase.dart';
import '../../domain/usecases/set_eq_gain_usecase.dart';
import '../../domain/usecases/set_eq_kill_usecase.dart';
import '../../domain/usecases/set_sfx_volume_usecase.dart';
import '../../domain/usecases/stop_sfx_usecase.dart';
import '../../domain/usecases/trigger_sfx_pad_usecase.dart';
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
    required SetDeckReverseUseCase setDeckReverse,
    required BrakeDeckUseCase brakeDeck,
    required BackspinDeckUseCase backspinDeck,
    required PrepareSfxUseCase prepareSfx,
    required TriggerSfxPadUseCase triggerSfxPad,
    required StopSfxUseCase stopSfx,
    required SetSfxVolumeUseCase setSfxVolume,
    required SetEqGainUseCase setEqGain,
    required SetEqKillUseCase setEqKill,
    required SetDeckFilterUseCase setDeckFilter,
    required SetDeckEffectUseCase setDeckEffect,
    required UnloadDeckUseCase unloadDeck,
    required LoadHotCuesUseCase loadHotCues,
    required SaveHotCuesUseCase saveHotCues,
    required SetDeckLoopUseCase setDeckLoop,
    required ClearDeckLoopUseCase clearDeckLoop,
    required GetDeckPositionUseCase getDeckPosition,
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
        _setDeckReverse = setDeckReverse,
        _brakeDeck = brakeDeck,
        _backspinDeck = backspinDeck,
        _prepareSfx = prepareSfx,
        _triggerSfxPad = triggerSfxPad,
        _stopSfx = stopSfx,
        _setSfxVolume = setSfxVolume,
        _setEqGain = setEqGain,
        _setEqKill = setEqKill,
        _setDeckFilter = setDeckFilter,
        _setDeckEffect = setDeckEffect,
        _unloadDeck = unloadDeck,
        _loadHotCues = loadHotCues,
        _saveHotCues = saveHotCues,
        _setDeckLoop = setDeckLoop,
        _clearDeckLoop = clearDeckLoop,
        _getDeckPosition = getDeckPosition,
        super(const DjStudioState()) {
    on<DjStudioStarted>(_onStarted);
    on<DjTrackLoadRequested>(_onTrackLoadRequested);
    on<DjPlayPauseToggled>(_onPlayPauseToggled);
    on<DjSeekRequested>(_onSeekRequested);
    on<DjDeckGainChanged>(_onDeckGainChanged);
    on<DjDeckRateChanged>(_onDeckRateChanged);
    on<DjCrossfaderMoved>(_onCrossfaderMoved);
    on<DjCrossfaderCurveChanged>(_onCrossfaderCurveChanged);
    on<DjBpmOctaveShifted>(_onBpmOctaveShifted);
    on<DjSyncRequested>(_onSyncRequested);
    on<DjReverseToggled>(_onReverseToggled);
    on<DjBrakeRequested>(_onBrakeRequested);
    on<DjBackspinRequested>(_onBackspinRequested);
    on<DjSfxPadPressed>(_onSfxPadPressed);
    on<DjSfxStopRequested>(_onSfxStopRequested);
    on<DjSfxVolumeChanged>(_onSfxVolumeChanged);
    on<DjEqChanged>(_onEqChanged);
    on<DjEqKillToggled>(_onEqKillToggled);
    on<DjFilterChanged>(_onFilterChanged);
    on<DjEffectChanged>(_onEffectChanged);
    on<DjQuantizeToggled>(_onQuantizeToggled);
    on<DjDeckEjected>(_onDeckEjected);
    on<DjDeckPageSelected>(_onDeckPageSelected);
    on<DjCuePressed>(_onCuePressed);
    on<DjCueClearModeToggled>(_onCueClearModeToggled);
    on<DjLoopRequested>(_onLoopRequested);
    on<DjLoopExited>(_onLoopExited);
    on<DjWaveformZoomToggled>(_onWaveformZoomToggled);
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
  final SetDeckReverseUseCase _setDeckReverse;
  final BrakeDeckUseCase _brakeDeck;
  final BackspinDeckUseCase _backspinDeck;
  final PrepareSfxUseCase _prepareSfx;
  final TriggerSfxPadUseCase _triggerSfxPad;
  final StopSfxUseCase _stopSfx;
  final SetSfxVolumeUseCase _setSfxVolume;
  final SetEqGainUseCase _setEqGain;
  final SetEqKillUseCase _setEqKill;
  final SetDeckFilterUseCase _setDeckFilter;
  final SetDeckEffectUseCase _setDeckEffect;
  final UnloadDeckUseCase _unloadDeck;
  final LoadHotCuesUseCase _loadHotCues;
  final SaveHotCuesUseCase _saveHotCues;
  final SetDeckLoopUseCase _setDeckLoop;
  final ClearDeckLoopUseCase _clearDeckLoop;
  final GetDeckPositionUseCase _getDeckPosition;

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

    // Neutral EQ and filter on both decks, in case an earlier session left
    // them set in the native engine.
    for (final DeckId deck in DeckId.values) {
      for (final EqBand band in EqBand.values) {
        _emitIfFailed(
          await _setEqGain(SetEqGainParams(deck: deck, band: band, gainDb: 0)),
          emit,
        );
        _emitIfFailed(
          await _setEqKill(SetEqKillParams(deck: deck, band: band, kill: false)),
          emit,
        );
      }
      _emitIfFailed(
        await _setDeckFilter(SetDeckFilterParams(deck: deck, value: 0)),
        emit,
      );
    }

    // Open the audio output and synthesize the pad sounds (the native side
    // does this off the UI thread); the pads stay disabled until it is done.
    final Result<void> sfx = await _prepareSfx(const NoParams());
    switch (sfx) {
      case Success<void>():
        emit(state.copyWith(isSfxReady: true));
        _emitIfFailed(
          await _setSfxVolume(SetSfxVolumeParams(volume: state.sfxVolume)),
          emit,
        );
      case Error<void>(:final failure):
        emit(state.copyWith(failure: failure));
    }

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

    final Result<TrackAnalysis> result = await _loadTrackToDeck(
      LoadTrackToDeckParams(deck: event.deck, track: event.track),
    );
    switch (result) {
      case Success<TrackAnalysis>(:final data):
        emit(
          state.withDeck(
            event.deck,
            state.deck(event.deck).copyWith(
                  track: event.track,
                  analysis: data,
                  bpmOctave: 0,
                  // The previous song's cues do not belong to this one.
                  cues: const HotCues(),
                  isLoading: false,
                ),
          ),
        );
        await _pushEffectTempo(event.deck, emit);
        await _restoreCues(event.deck, event.track.id, emit);
      case Error<TrackAnalysis>(:final failure):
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
            isReversed: engineState.isReversed,
            isLooping: engineState.isLooping,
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
    await _pushEffectTempo(event.deck, emit);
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

  Future<void> _onReverseToggled(
    DjReverseToggled event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    if (!deck.hasTrack) return;
    _emitIfFailed(
      await _setDeckReverse(
        SetDeckReverseParams(deck: event.deck, reversed: !deck.isReversed),
      ),
      emit,
    );
  }

  Future<void> _onBrakeRequested(
    DjBrakeRequested event,
    Emitter<DjStudioState> emit,
  ) async {
    if (!state.deck(event.deck).isPlaying) return;
    _emitIfFailed(await _brakeDeck(BrakeDeckParams(deck: event.deck)), emit);
  }

  Future<void> _onBackspinRequested(
    DjBackspinRequested event,
    Emitter<DjStudioState> emit,
  ) async {
    if (!state.deck(event.deck).isPlaying) return;
    _emitIfFailed(
      await _backspinDeck(BackspinDeckParams(deck: event.deck)),
      emit,
    );
  }

  Future<void> _onSfxPadPressed(
    DjSfxPadPressed event,
    Emitter<DjStudioState> emit,
  ) async {
    if (!state.isSfxReady) return;
    _emitIfFailed(
      await _triggerSfxPad(TriggerSfxPadParams(pad: event.pad)),
      emit,
    );
  }

  Future<void> _onSfxStopRequested(
    DjSfxStopRequested event,
    Emitter<DjStudioState> emit,
  ) async {
    _emitIfFailed(await _stopSfx(const NoParams()), emit);
  }

  Future<void> _onSfxVolumeChanged(
    DjSfxVolumeChanged event,
    Emitter<DjStudioState> emit,
  ) async {
    emit(state.copyWith(sfxVolume: event.volume));
    _emitIfFailed(
      await _setSfxVolume(SetSfxVolumeParams(volume: event.volume)),
      emit,
    );
  }

  Future<void> _onEqChanged(
    DjEqChanged event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    emit(
      state.withDeck(
        event.deck,
        deck.copyWith(eq: deck.eq.withPosition(event.band, event.position)),
      ),
    );
    _emitIfFailed(
      await _setEqGain(
        SetEqGainParams(
          deck: event.deck,
          band: event.band,
          gainDb: EqMath.positionToDb(event.position),
        ),
      ),
      emit,
    );
  }

  Future<void> _onEqKillToggled(
    DjEqKillToggled event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    final bool kill = !deck.eq.isKilled(event.band);
    emit(
      state.withDeck(
        event.deck,
        deck.copyWith(eq: deck.eq.withKill(event.band, kill)),
      ),
    );
    _emitIfFailed(
      await _setEqKill(
        SetEqKillParams(deck: event.deck, band: event.band, kill: kill),
      ),
      emit,
    );
  }

  Future<void> _onFilterChanged(
    DjFilterChanged event,
    Emitter<DjStudioState> emit,
  ) async {
    emit(
      state.withDeck(
        event.deck,
        state.deck(event.deck).copyWith(filter: event.value),
      ),
    );
    _emitIfFailed(
      await _setDeckFilter(
        SetDeckFilterParams(deck: event.deck, value: event.value),
      ),
      emit,
    );
  }

  Future<void> _onEffectChanged(
    DjEffectChanged event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    emit(state.withDeck(event.deck, deck.copyWith(effect: event.settings)));
    _emitIfFailed(
      await _setDeckEffect(
        SetDeckEffectParams(
          deck: event.deck,
          settings: event.settings,
          bpm: deck.playingBpm,
        ),
      ),
      emit,
    );
  }

  /// An echo is timed to the beat, so it follows the deck's tempo: when the
  /// speed, the x2 / /2 correction or the song changes, the echo time is
  /// worked out again. Nothing else needs it.
  Future<void> _pushEffectTempo(
    DeckId deck,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState view = state.deck(deck);
    if (!view.effect.enabled || view.effect.type != DeckEffectType.echo) return;
    _emitIfFailed(
      await _setDeckEffect(
        SetDeckEffectParams(
          deck: deck,
          settings: view.effect,
          bpm: view.playingBpm,
        ),
      ),
      emit,
    );
  }

  void _onDeckPageSelected(
    DjDeckPageSelected event,
    Emitter<DjStudioState> emit,
  ) {
    final DjDeckViewState deck = state.deck(event.deck);
    final DeckPage next =
        deck.page == event.page ? DeckPage.transport : event.page;
    emit(state.withDeck(event.deck, deck.copyWith(page: next)));
  }

  void _onCueClearModeToggled(
    DjCueClearModeToggled event,
    Emitter<DjStudioState> emit,
  ) {
    final DjDeckViewState deck = state.deck(event.deck);
    emit(
      state.withDeck(
        event.deck,
        deck.copyWith(cueClearMode: !deck.cueClearMode),
      ),
    );
  }

  Future<void> _onCuePressed(
    DjCuePressed event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    if (!deck.hasTrack) return;

    if (deck.cueClearMode) {
      final HotCues cleared = deck.cues.withSlot(event.slot, null);
      emit(state.withDeck(event.deck, deck.copyWith(cues: cleared)));
      await _persistCues(deck.track!.id, cleared, emit);
      return;
    }

    final Duration? saved = deck.cues[event.slot];
    if (saved == null) {
      // Empty slot: store the EXACT playhead position - not the up-to-100 ms
      // old one that is on screen, which would put the cue early.
      final Result<Duration> position =
          await _getDeckPosition(GetDeckPositionParams(deck: event.deck));
      switch (position) {
        case Success<Duration>(:final data):
          final DjDeckViewState latest = state.deck(event.deck);
          final Duration where = _onTheBeat(latest, data);
          final HotCues updated = latest.cues.withSlot(event.slot, where);
          emit(state.withDeck(event.deck, latest.copyWith(cues: updated)));
          await _persistCues(deck.track!.id, updated, emit);
        case Error<Duration>(:final failure):
          emit(state.copyWith(failure: failure));
      }
      return;
    }

    // Set slot: jump there (click-free) and play.
    _emitIfFailed(
      await _seekDeck(SeekDeckParams(deck: event.deck, position: saved)),
      emit,
    );
    if (!deck.isPlaying) {
      await _yieldMainPlayer(emit);
      _emitIfFailed(await _playDeck(PlayDeckParams(deck: event.deck)), emit);
    }
  }

  Future<void> _onDeckEjected(
    DjDeckEjected event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    if (!deck.hasTrack || deck.isLoading) return;
    if (deck.isPlaying) {
      // Let the deck fade out first (5 ms), so the eject does not click.
      _emitIfFailed(await _pauseDeck(PauseDeckParams(deck: event.deck)), emit);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    emit(state.withDeck(event.deck, state.deck(event.deck).ejected()));
    _emitIfFailed(await _unloadDeck(UnloadDeckParams(deck: event.deck)), emit);
  }

  void _onQuantizeToggled(
    DjQuantizeToggled event,
    Emitter<DjStudioState> emit,
  ) {
    final DjDeckViewState deck = state.deck(event.deck);
    emit(state.withDeck(event.deck, deck.copyWith(quantize: !deck.quantize)));
  }

  /// [position], moved to the nearest beat when the deck's quantize is on and
  /// its beats are known - otherwise exactly where it is.
  Duration _onTheBeat(DjDeckViewState deck, Duration position) {
    final BeatGrid? grid = deck.beatGrid;
    if (!deck.quantize || grid == null) return position;
    return grid.snap(position, limit: deck.duration);
  }

  /// Brings back the cues saved with the song that was just loaded.
  Future<void> _restoreCues(
    DeckId deck,
    String trackId,
    Emitter<DjStudioState> emit,
  ) async {
    final Result<HotCues> saved =
        await _loadHotCues(LoadHotCuesParams(trackId: trackId));
    if (saved case Success<HotCues>(:final data)) {
      final DjDeckViewState latest = state.deck(deck);
      // Another song may have been loaded while this was being read.
      if (latest.track?.id != trackId) return;
      emit(state.withDeck(deck, latest.copyWith(cues: data)));
    }
  }

  Future<void> _persistCues(
    String trackId,
    HotCues cues,
    Emitter<DjStudioState> emit,
  ) async {
    _emitIfFailed(
      await _saveHotCues(SaveHotCuesParams(trackId: trackId, cues: cues)),
      emit,
    );
  }

  Future<void> _onLoopRequested(
    DjLoopRequested event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    final double? bpm = deck.bpm;
    if (!deck.hasTrack || bpm == null) return;

    // Pressing the loop that is already running leaves it.
    if (deck.isLooping && deck.loopBeats == event.beats) {
      _emitIfFailed(
        await _clearDeckLoop(ClearDeckLoopParams(deck: event.deck)),
        emit,
      );
      return;
    }

    final Result<Duration> position =
        await _getDeckPosition(GetDeckPositionParams(deck: event.deck));
    switch (position) {
      case Success<Duration>(:final data):
        // The length comes from the tempo as shown - including the user's
        // x2 / /2 correction - and is in track time, so changing the deck's
        // speed afterwards scales the loop like on a turntable.
        final Duration length = Duration(
          microseconds: (event.beats * 60.0 / bpm * 1000000).round(),
        );
        final Duration start = _onTheBeat(state.deck(event.deck), data);
        emit(
          state.withDeck(
            event.deck,
            state.deck(event.deck).copyWith(
                  loopBeats: event.beats,
                  loopStart: start,
                  loopLength: length,
                ),
          ),
        );
        _emitIfFailed(
          await _setDeckLoop(
            SetDeckLoopParams(deck: event.deck, start: start, length: length),
          ),
          emit,
        );
      case Error<Duration>(:final failure):
        emit(state.copyWith(failure: failure));
    }
  }

  void _onWaveformZoomToggled(
    DjWaveformZoomToggled event,
    Emitter<DjStudioState> emit,
  ) {
    final DjDeckViewState deck = state.deck(event.deck);
    emit(
      state.withDeck(
        event.deck,
        deck.copyWith(waveformZoomed: !deck.waveformZoomed),
      ),
    );
  }

  Future<void> _onLoopExited(
    DjLoopExited event,
    Emitter<DjStudioState> emit,
  ) async {
    _emitIfFailed(
      await _clearDeckLoop(ClearDeckLoopParams(deck: event.deck)),
      emit,
    );
  }

  Future<void> _onBpmOctaveShifted(
    DjBpmOctaveShifted event,
    Emitter<DjStudioState> emit,
  ) async {
    final DjDeckViewState deck = state.deck(event.deck);
    int shifted = deck.bpmOctave + event.shift;
    if (shifted > 1) shifted = 1;
    if (shifted < -1) shifted = -1;
    emit(state.withDeck(event.deck, deck.copyWith(bpmOctave: shifted)));
    await _pushEffectTempo(event.deck, emit);
  }

  /// One-shot tempo match: sets this deck's speed so its tempo equals the
  /// other deck's CURRENT tempo (the other deck's own speed setting
  /// included). It does not follow later speed changes, and it matches
  /// tempo only - not beat alignment.
  void _onSyncRequested(DjSyncRequested event, Emitter<DjStudioState> emit) {
    final DeckId other = event.deck == DeckId.a ? DeckId.b : DeckId.a;
    final double? mine = state.deck(event.deck).bpm;
    final double? theirs = state.deck(other).playingBpm;
    if (mine == null || theirs == null) return;

    final double targetRate = theirs / mine;
    if (targetRate < DjLimits.minRate || targetRate > DjLimits.maxRate) {
      emit(
        state.copyWith(
          failure: const UnknownFailure(
            'The tempos are too far apart to sync - try the x2 or /2 button.',
          ),
        ),
      );
      return;
    }
    add(DjDeckRateChanged(deck: event.deck, rate: targetRate));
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
