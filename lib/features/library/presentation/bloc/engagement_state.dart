import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

class EngagementState extends Equatable {
  const EngagementState({
    this.favorites = const <Track>[],
    this.recentlyPlayed = const <Track>[],
    this.mostPlayed = const <Track>[],
    this.favoriteTrackIds = const <String>{},
    this.isLoading = false,
  });

  final List<Track> favorites;
  final List<Track> recentlyPlayed;
  final List<Track> mostPlayed;

  /// Kept alongside [favorites] so any track row anywhere in the app
  /// (Songs tab, playlist detail, search results) can show a filled vs.
  /// outline heart instantly via a Set lookup, without a per-row
  /// network/DB call.
  final Set<String> favoriteTrackIds;
  final bool isLoading;

  EngagementState copyWith({
    List<Track>? favorites,
    List<Track>? recentlyPlayed,
    List<Track>? mostPlayed,
    Set<String>? favoriteTrackIds,
    bool? isLoading,
  }) {
    return EngagementState(
      favorites: favorites ?? this.favorites,
      recentlyPlayed: recentlyPlayed ?? this.recentlyPlayed,
      mostPlayed: mostPlayed ?? this.mostPlayed,
      favoriteTrackIds: favoriteTrackIds ?? this.favoriteTrackIds,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        favorites,
        recentlyPlayed,
        mostPlayed,
        favoriteTrackIds,
        isLoading,
      ];
}
