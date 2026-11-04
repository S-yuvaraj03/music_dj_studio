import '../../../../core/error/result.dart';
import '../entities/playlist.dart';

abstract interface class PlaylistRepository {
  Future<Result<List<Playlist>>> getPlaylists();
  Future<Result<Playlist>> createPlaylist(String name);
  Future<Result<void>> renamePlaylist(String playlistId, String newName);
  Future<Result<void>> deletePlaylist(String playlistId);
  Future<Result<void>> reorderPlaylists(List<String> orderedPlaylistIds);
  Future<Result<void>> toggleFavoritePlaylist(String playlistId);

  Future<Result<void>> addTrackToPlaylist(String playlistId, String trackId);
  Future<Result<void>> removeTrackFromPlaylist(
    String playlistId,
    String trackId,
  );
  Future<Result<void>> reorderPlaylistTracks(
    String playlistId,
    List<String> orderedTrackIds,
  );
}
