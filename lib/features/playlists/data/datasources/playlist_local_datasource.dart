import 'dart:math';

import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/playlists/data/models/playlist_hive_model.dart';

/// Box name is scoped per-user - this is what keeps shared-device
/// profiles' playlists fully separate.
String _boxNameForUser(String userId) => 'playlists_$userId';

/// Generates a unique-enough local ID without adding the `uuid` package
/// (not in our locked dependency list) - timestamp + random suffix is
/// sufficient for a locally-generated, per-user-scoped identifier.
String _generateLocalId() {
  final int timestamp = DateTime.now().microsecondsSinceEpoch;
  final int randomSuffix = Random().nextInt(0xFFFFFF);
  return '${timestamp}_$randomSuffix';
}

class PlaylistLocalDataSource {
  const PlaylistLocalDataSource();

  Future<Box<PlaylistHiveModel>> _box(String userId) =>
      Hive.openBox<PlaylistHiveModel>(_boxNameForUser(userId));

  Future<List<PlaylistHiveModel>> getPlaylists(String userId) async {
    final Box<PlaylistHiveModel> box = await _box(userId);
    final List<PlaylistHiveModel> playlists = box.values.toList()
      ..sort(
        (PlaylistHiveModel a, PlaylistHiveModel b) =>
            a.displayOrder.compareTo(b.displayOrder),
      );
    return playlists;
  }

  Future<PlaylistHiveModel?> getPlaylist(
    String userId,
    String playlistId,
  ) async {
    final Box<PlaylistHiveModel> box = await _box(userId);
    return box.get(playlistId);
  }

  Future<PlaylistHiveModel> createPlaylist(String userId, String name) async {
    final Box<PlaylistHiveModel> box = await _box(userId);
    final PlaylistHiveModel playlist = PlaylistHiveModel(
      id: _generateLocalId(),
      name: name,
      trackIds: const <String>[],
      isFavorite: false,
      displayOrder: box.length,
      createdAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    await box.put(playlist.id, playlist);
    return playlist;
  }

  Future<void> savePlaylist(String userId, PlaylistHiveModel playlist) async {
    final Box<PlaylistHiveModel> box = await _box(userId);
    await box.put(playlist.id, playlist);
  }

  Future<void> deletePlaylist(String userId, String playlistId) async {
    final Box<PlaylistHiveModel> box = await _box(userId);
    await box.delete(playlistId);
  }
}
