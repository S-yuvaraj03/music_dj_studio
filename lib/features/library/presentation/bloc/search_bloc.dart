import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/usecases/add_recent_search_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_recent_searches_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/search_tracks_usecase.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_state.dart';

/// Debounce delay for typeahead search - short enough to feel instant,
/// long enough to avoid a query per keystroke on a large library.
const Duration searchDebounceDelay = Duration(milliseconds: 250);

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({
    required SearchTracksUseCase searchTracks,
    required GetRecentSearchesUseCase getRecentSearches,
    required AddRecentSearchUseCase addRecentSearch,
  })  : _searchTracks = searchTracks,
        _getRecentSearches = getRecentSearches,
        _addRecentSearch = addRecentSearch,
        super(const SearchState()) {
    on<SearchQueryChanged>(_onQueryChanged);
    on<SearchSubmitted>(_onSubmitted);
    on<SearchRecentRequested>(_onRecentRequested);
    on<SearchRecentCleared>(_onRecentCleared);
  }

  final SearchTracksUseCase _searchTracks;
  final GetRecentSearchesUseCase _getRecentSearches;
  final AddRecentSearchUseCase _addRecentSearch;

  Timer? _debounceTimer;

  Future<void> _onQueryChanged(
    SearchQueryChanged event,
    Emitter<SearchState> emit,
  ) async {
    emit(state.copyWith(query: event.query, isSearching: true));

    _debounceTimer?.cancel();
    final Completer<void> debounceCompleter = Completer<void>();
    _debounceTimer = Timer(searchDebounceDelay, debounceCompleter.complete);

    await debounceCompleter.future;
    if (emit.isDone) return;

    await _runSearch(event.query, emit);
  }

  Future<void> _onSubmitted(
    SearchSubmitted event,
    Emitter<SearchState> emit,
  ) async {
    _debounceTimer?.cancel();
    await _addRecentSearch(AddRecentSearchParams(event.query));
    await _runSearch(event.query, emit);
  }

  Future<void> _runSearch(String query, Emitter<SearchState> emit) async {
    final Result<List<Track>> result = await _searchTracks(
      SearchTracksParams(query),
    );

    switch (result) {
      case Success<List<Track>>(:final data):
        emit(state.copyWith(results: data, isSearching: false));
      case Error<List<Track>>():
        emit(state.copyWith(results: const <Track>[], isSearching: false));
    }
  }

  Future<void> _onRecentRequested(
    SearchRecentRequested event,
    Emitter<SearchState> emit,
  ) async {
    final Result<List<String>> result =
        await _getRecentSearches(const NoParams());
    emit(state.copyWith(recentSearches: result.valueOrNull ?? <String>[]));
  }

  Future<void> _onRecentCleared(
    SearchRecentCleared event,
    Emitter<SearchState> emit,
  ) async {
    emit(state.copyWith(recentSearches: const <String>[]));
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }
}
