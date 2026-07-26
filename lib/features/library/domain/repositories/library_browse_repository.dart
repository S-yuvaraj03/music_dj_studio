import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';
import 'package:music_dj_studio/features/library/domain/entities/artist.dart';
import 'package:music_dj_studio/features/library/domain/entities/folder_group.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

/// Contract for browsing, searching, and organizing the already-scanned
/// library. Reads from the same Hive track cache Day 4's
/// `LibraryRepository` populates, but is kept as a separate contract
/// since it never scans - it only groups/filters/persists overrides, a
/// distinct responsibility.
abstract interface class LibraryBrowseRepository {
  Future<Result<List<Album>>> getAlbums();
  Future<Result<List<Artist>>> getArtists();

  /// Android-only - returns an empty list on iOS (see [FolderGroup] doc).
  Future<Result<List<FolderGroup>>> getFolders();

  /// Day 8 addition: every track belonging to [albumId], for the Album
  /// Detail screen. Same "group cached tracks" responsibility as
  /// [getAlbums]/[getArtists], so added here rather than a new repository.
  Future<Result<List<Track>>> getTracksForAlbum(String albumId);

  /// Day 8 addition: every track whose artist credit includes
  /// [artistName] as one of its split components (see the grouping
  /// note on `Artist` - "A, B" matches both "A" and "B"). Powers the
  /// Artist Detail screen.
  Future<Result<List<Track>>> getTracksForArtist(String artistName);

  /// Renames an album by writing to the local override layer only - the
  /// underlying files/MediaStore metadata are never touched.
  Future<Result<void>> renameAlbum(String albumId, String newName);

  /// Persists a new manual sort order for albums.
  Future<Result<void>> reorderAlbums(List<String> orderedAlbumIds);

  /// Instant local search across title/artist/album - no network.
  Future<Result<List<Track>>> searchTracks(String query);

  Future<Result<List<String>>> getRecentSearches();
  Future<Result<void>> addRecentSearch(String query);
  Future<Result<void>> clearRecentSearches();

  /// Persisted Grid/List display preference for the browse tabs.
  Future<Result<bool>> getUseGridView();
  Future<Result<void>> setUseGridView(bool useGrid);
}
