import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:music_dj_studio/features/playlists/data/models/playlist_hive_model.dart';

/// Syncs playlist changes to Firestore under `users/{userId}/playlists`,
/// so preferences can be restored on a new device (see Settings ->
/// Backup & Restore, Day 13).
///
/// **This is deliberately fire-and-forget and never surfaces failures to
/// the caller.** Local Hive is the source of truth for the offline-first
/// model - if Firestore sync fails (no internet, quota, etc), the local
/// operation has already succeeded and the user's action is not blocked
/// or rolled back. Sync failures are logged via [debugPrint] only.
class PlaylistRemoteDataSource {
  const PlaylistRemoteDataSource({FirebaseFirestore? firestore})
      : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  Future<void> syncPlaylist(String userId, PlaylistHiveModel playlist) async {
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('playlists')
          .doc(playlist.id)
          .set(<String, dynamic>{
        'name': playlist.name,
        'trackIds': playlist.trackIds,
        'isFavorite': playlist.isFavorite,
        'displayOrder': playlist.displayOrder,
        'createdAtEpochMs': playlist.createdAtEpochMs,
      });
    } catch (e) {
      debugPrint('Playlist Firestore sync failed (non-fatal): $e');
    }
  }

  Future<void> deleteSyncedPlaylist(String userId, String playlistId) async {
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('playlists')
          .doc(playlistId)
          .delete();
    } catch (e) {
      debugPrint('Playlist Firestore delete-sync failed (non-fatal): $e');
    }
  }
}
