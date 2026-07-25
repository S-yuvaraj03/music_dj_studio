import 'dart:async';

import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/user/current_user_provider.dart';
import 'package:music_dj_studio/features/playlists/data/datasources/playlist_local_datasource.dart';
import 'package:music_dj_studio/features/playlists/data/datasources/playlist_remote_datasource.dart';
import 'package:music_dj_studio/features/playlists/data/models/playlist_hive_model.dart';
import 'package:music_dj_studio/features/playlists/domain/entities/playlist.dart';
import 'package:music_dj_studio/features/playlists/domain/repositories/playlist_repository.dart';

class PlaylistRepositoryImpl implements PlaylistRepository {
  const PlaylistRepositoryImpl(
    this._local,
    this._remote,
    this._currentUserProvider,
  );

  final PlaylistLocalDataSource _local;
  final PlaylistRemoteDataSource _remote;
  final CurrentUserProvider _currentUserProvider;

  /// Every method resolves the current userId first via one guard
  /// clause - if no profile is signed in (shouldn't happen past the
  /// Splash/Login gate, but handled defensively), every operation fails
  /// cleanly with [AuthFailure] rather than crashing or writing to a
  /// wrong/null-scoped box.
  Future<Result<T>> _withUserId<T>(
    Future<Result<T>> Function(String userId) action,
  ) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return Error<T>(const AuthFailure());
    return action(userId);
  }

  @override
  Future<Result<List<Playlist>>> getPlaylists() {
    return _withUserId((String userId) async {
      final List<PlaylistHiveModel> models =
          await _local.getPlaylists(userId);
      return Success(
        models.map((PlaylistHiveModel m) => m.toEntity()).toList(),
      );
    });
  }

  @override
  Future<Result<Playlist>> createPlaylist(String name) {
    return _withUserId((String userId) async {
      final PlaylistHiveModel created =
          await _local.createPlaylist(userId, name);
      unawaited(_remote.syncPlaylist(userId, created));
      return Success(created.toEntity());
    });
  }

  @override
  Future<Result<void>> renamePlaylist(String playlistId, String newName) {
    return _withUserId(
      (String userId) => _mutatePlaylist(
        userId,
        playlistId,
        (PlaylistHiveModel p) => p.copyWith(name: newName),
      ),
    );
  }

  @override
  Future<Result<void>> deletePlaylist(String playlistId) {
    return _withUserId((String userId) async {
      await _local.deletePlaylist(userId, playlistId);
      unawaited(_remote.deleteSyncedPlaylist(userId, playlistId));
      return const Success<void>(null);
    });
  }

  @override
  Future<Result<void>> reorderPlaylists(List<String> orderedPlaylistIds) {
    return _withUserId((String userId) async {
      for (int i = 0; i < orderedPlaylistIds.length; i++) {
        final PlaylistHiveModel? playlist = await _local.getPlaylist(
          userId,
          orderedPlaylistIds[i],
        );
        if (playlist == null) continue;
        final PlaylistHiveModel updated = playlist.copyWith(displayOrder: i);
        await _local.savePlaylist(userId, updated);
        unawaited(_remote.syncPlaylist(userId, updated));
      }
      return const Success<void>(null);
    });
  }

  @override
  Future<Result<void>> toggleFavoritePlaylist(String playlistId) {
    return _withUserId(
      (String userId) => _mutatePlaylist(
        userId,
        playlistId,
        (PlaylistHiveModel p) => p.copyWith(isFavorite: !p.isFavorite),
      ),
    );
  }

  @override
  Future<Result<void>> addTrackToPlaylist(
    String playlistId,
    String trackId,
  ) {
    return _withUserId(
      (String userId) => _mutatePlaylist(
        userId,
        playlistId,
        (PlaylistHiveModel p) => p.trackIds.contains(trackId)
            ? p
            : p.copyWith(trackIds: <String>[...p.trackIds, trackId]),
      ),
    );
  }

  @override
  Future<Result<void>> removeTrackFromPlaylist(
    String playlistId,
    String trackId,
  ) {
    return _withUserId(
      (String userId) => _mutatePlaylist(
        userId,
        playlistId,
        (PlaylistHiveModel p) => p.copyWith(
          trackIds:
              p.trackIds.where((String id) => id != trackId).toList(),
        ),
      ),
    );
  }

  @override
  Future<Result<void>> reorderPlaylistTracks(
    String playlistId,
    List<String> orderedTrackIds,
  ) {
    return _withUserId(
      (String userId) => _mutatePlaylist(
        userId,
        playlistId,
        (PlaylistHiveModel p) => p.copyWith(trackIds: orderedTrackIds),
      ),
    );
  }

  /// Shared read-modify-write-and-sync helper - every mutation method
  /// above is a one-line call into this, avoiding duplicated
  /// get-null-check-save-sync boilerplate across 5 different methods.
  Future<Result<void>> _mutatePlaylist(
    String userId,
    String playlistId,
    PlaylistHiveModel Function(PlaylistHiveModel current) mutate,
  ) async {
    final PlaylistHiveModel? current = await _local.getPlaylist(
      userId,
      playlistId,
    );
    if (current == null) return const Error<void>(CacheFailure());

    final PlaylistHiveModel updated = mutate(current);
    await _local.savePlaylist(userId, updated);
    unawaited(_remote.syncPlaylist(userId, updated));
    return const Success<void>(null);
  }
}
