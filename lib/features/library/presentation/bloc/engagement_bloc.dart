import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/track.dart';
import '../../domain/usecases/get_favorite_tracks_usecase.dart';
import '../../domain/usecases/get_most_played_usecase.dart';
import '../../domain/usecases/get_recently_played_usecase.dart';
import '../../domain/usecases/record_track_played_usecase.dart';
import '../../domain/usecases/toggle_favorite_track_usecase.dart';
import 'engagement_event.dart';
import 'engagement_state.dart';

class EngagementBloc extends Bloc<EngagementEvent, EngagementState> {
  EngagementBloc({
    required GetFavoriteTracksUseCase getFavoriteTracks,
    required GetRecentlyPlayedUseCase getRecentlyPlayed,
    required GetMostPlayedUseCase getMostPlayed,
    required ToggleFavoriteTrackUseCase toggleFavoriteTrack,
    required RecordTrackPlayedUseCase recordTrackPlayed,
  })  : _getFavoriteTracks = getFavoriteTracks,
        _getRecentlyPlayed = getRecentlyPlayed,
        _getMostPlayed = getMostPlayed,
        _toggleFavoriteTrack = toggleFavoriteTrack,
        _recordTrackPlayed = recordTrackPlayed,
        super(const EngagementState()) {
    on<EngagementLoadRequested>(_onLoad);
    on<EngagementToggleFavoriteRequested>(_onToggleFavorite);
    on<EngagementTrackTappedForPlayback>(_onTrackTapped);
  }

  final GetFavoriteTracksUseCase _getFavoriteTracks;
  final GetRecentlyPlayedUseCase _getRecentlyPlayed;
  final GetMostPlayedUseCase _getMostPlayed;
  final ToggleFavoriteTrackUseCase _toggleFavoriteTrack;
  final RecordTrackPlayedUseCase _recordTrackPlayed;

  Future<void> _onLoad(
    EngagementLoadRequested event,
    Emitter<EngagementState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));

    final Result<List<Track>> favoritesResult =
        await _getFavoriteTracks(const NoParams());
    final Result<List<Track>> recentResult =
        await _getRecentlyPlayed(const NoParams());
    final Result<List<Track>> mostPlayedResult =
        await _getMostPlayed(const NoParams());

    final List<Track> favorites = favoritesResult.valueOrNull ?? <Track>[];

    emit(
      state.copyWith(
        favorites: favorites,
        recentlyPlayed: recentResult.valueOrNull ?? <Track>[],
        mostPlayed: mostPlayedResult.valueOrNull ?? <Track>[],
        favoriteTrackIds: favorites.map((Track t) => t.id).toSet(),
        isLoading: false,
      ),
    );
  }

  Future<void> _onToggleFavorite(
    EngagementToggleFavoriteRequested event,
    Emitter<EngagementState> emit,
  ) async {
    await _toggleFavoriteTrack(ToggleFavoriteTrackParams(event.trackId));
    add(const EngagementLoadRequested());
  }

  Future<void> _onTrackTapped(
    EngagementTrackTappedForPlayback event,
    Emitter<EngagementState> emit,
  ) async {
    await _recordTrackPlayed(RecordTrackPlayedParams(event.trackId));
    add(const EngagementLoadRequested());
  }
}
