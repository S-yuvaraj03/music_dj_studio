import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

class SearchState extends Equatable {
  const SearchState({
    this.query = '',
    this.results = const <Track>[],
    this.recentSearches = const <String>[],
    this.isSearching = false,
  });

  final String query;
  final List<Track> results;
  final List<String> recentSearches;
  final bool isSearching;

  bool get showRecentSearches => query.trim().isEmpty;

  SearchState copyWith({
    String? query,
    List<Track>? results,
    List<String>? recentSearches,
    bool? isSearching,
  }) {
    return SearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      recentSearches: recentSearches ?? this.recentSearches,
      isSearching: isSearching ?? this.isSearching,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        query,
        results,
        recentSearches,
        isSearching,
      ];
}
