import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_browse_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/models/album_override_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/track_hive_model.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';
import 'package:music_dj_studio/features/library/domain/entities/artist.dart';
import 'package:music_dj_studio/features/library/domain/entities/folder_group.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_browse_repository.dart';

class LibraryBrowseRepositoryImpl implements LibraryBrowseRepository {
  const LibraryBrowseRepositoryImpl(this._tracksSource, this._browseLocal);

  final LibraryLocalDataSource _tracksSource;
  final LibraryBrowseLocalDataSource _browseLocal;

  @override
  Future<Result<List<Album>>> getAlbums() async {
    final List<TrackHiveModel> tracks = await _tracksSource.getAllTracks();
    final Map<String, AlbumOverrideHiveModel> overrides =
        await _browseLocal.getAllOverrides();

    final List<Album> albums = await compute(
      _groupAlbumsInIsolate,
      _AlbumGroupingInput(tracks: tracks, overrides: overrides),
    );
    return Success(albums);
  }

  @override
  Future<Result<List<Artist>>> getArtists() async {
    final List<TrackHiveModel> tracks = await _tracksSource.getAllTracks();
    final List<Artist> artists = await compute(_groupArtistsInIsolate, tracks);
    return Success(artists);
  }

  @override
  Future<Result<List<FolderGroup>>> getFolders() async {
    if (!Platform.isAndroid) {
      return const Success<List<FolderGroup>>(<FolderGroup>[]);
    }

    final List<TrackHiveModel> tracks = await _tracksSource.getAllTracks();
    final List<FolderGroup> folders = await compute(
      _groupFoldersInIsolate,
      tracks,
    );
    return Success(folders);
  }

  @override
  Future<Result<List<Track>>> getTracksForAlbum(String albumId) async {
    final List<TrackHiveModel> tracks = await _tracksSource.getAllTracks();
    final List<Track> matches = tracks
        .where((TrackHiveModel t) => (t.albumId ?? t.album) == albumId)
        .map((TrackHiveModel t) => t.toEntity())
        .toList();
    return Success(matches);
  }

  @override
  Future<Result<List<Track>>> getTracksForArtist(String artistName) async {
    final List<TrackHiveModel> tracks = await _tracksSource.getAllTracks();
    final List<Track> matches = tracks
        .where(
          (TrackHiveModel t) =>
              _splitArtistComponents(t.artist).contains(artistName),
        )
        .map((TrackHiveModel t) => t.toEntity())
        .toList();
    return Success(matches);
  }

  @override
  Future<Result<void>> renameAlbum(String albumId, String newName) async {
    final Map<String, AlbumOverrideHiveModel> overrides =
        await _browseLocal.getAllOverrides();
    final AlbumOverrideHiveModel existing =
        overrides[albumId] ?? AlbumOverrideHiveModel(albumId: albumId);
    await _browseLocal.saveOverride(existing.copyWith(customName: newName));
    return const Success<void>(null);
  }

  @override
  Future<Result<void>> reorderAlbums(List<String> orderedAlbumIds) async {
    final Map<String, AlbumOverrideHiveModel> overrides =
        await _browseLocal.getAllOverrides();

    for (int i = 0; i < orderedAlbumIds.length; i++) {
      final String albumId = orderedAlbumIds[i];
      final AlbumOverrideHiveModel existing =
          overrides[albumId] ?? AlbumOverrideHiveModel(albumId: albumId);
      await _browseLocal.saveOverride(existing.copyWith(displayOrder: i));
    }
    return const Success<void>(null);
  }

  @override
  Future<Result<List<Track>>> searchTracks(String query) async {
    final String normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return const Success<List<Track>>(<Track>[]);

    final List<TrackHiveModel> tracks = await _tracksSource.getAllTracks();
    final List<Track> matches = tracks
        .where(
          (TrackHiveModel t) =>
              t.title.toLowerCase().contains(normalized) ||
              t.artist.toLowerCase().contains(normalized) ||
              t.album.toLowerCase().contains(normalized),
        )
        .map((TrackHiveModel t) => t.toEntity())
        .toList();

    return Success(matches);
  }

  @override
  Future<Result<List<String>>> getRecentSearches() async {
    return Success(await _browseLocal.getRecentSearches());
  }

  @override
  Future<Result<void>> addRecentSearch(String query) async {
    await _browseLocal.addRecentSearch(query);
    return const Success<void>(null);
  }

  @override
  Future<Result<void>> clearRecentSearches() async {
    await _browseLocal.clearRecentSearches();
    return const Success<void>(null);
  }

  @override
  Future<Result<bool>> getUseGridView() async {
    return Success(await _browseLocal.getUseGridView());
  }

  @override
  Future<Result<void>> setUseGridView(bool useGrid) async {
    await _browseLocal.setUseGridView(useGrid);
    return const Success<void>(null);
  }
}

/// Bundled input for the album-grouping Isolate call - [compute] takes a
/// single argument, so overrides travel alongside the tracks.
class _AlbumGroupingInput {
  const _AlbumGroupingInput({required this.tracks, required this.overrides});

  final List<TrackHiveModel> tracks;
  final Map<String, AlbumOverrideHiveModel> overrides;
}

/// Runs in a background Isolate. Must be top-level - no instance access.
List<Album> _groupAlbumsInIsolate(_AlbumGroupingInput input) {
  final Map<String, List<TrackHiveModel>> byAlbumId =
      <String, List<TrackHiveModel>>{};

  for (final TrackHiveModel t in input.tracks) {
    final String key = t.albumId ?? t.album;
    byAlbumId.putIfAbsent(key, () => <TrackHiveModel>[]).add(t);
  }

  final List<Album> albums = byAlbumId.entries.map((
    MapEntry<String, List<TrackHiveModel>> entry,
  ) {
    final TrackHiveModel first = entry.value.first;
    final AlbumOverrideHiveModel? override = input.overrides[entry.key];

    return Album(
      albumId: entry.key,
      displayName: override?.customName ?? first.album,
      artistName: first.artist,
      trackCount: entry.value.length,
      displayOrder: override?.displayOrder ?? 0,
      albumArtUri: first.albumArtUri,
    );
  }).toList();

  albums.sort((Album a, Album b) => a.displayOrder.compareTo(b.displayOrder));
  return albums;
}

/// Splits a raw artist credit string (e.g. "A, B" or "A / B" or
/// "A - B") into individual artist name components, trimmed and
/// deduplicated. Shared by both [_groupArtistsInIsolate] and
/// [LibraryBrowseRepositoryImpl.getTracksForArtist] so the two stay
/// consistent (DRY) - grouping and lookup must agree on what counts as
/// "the same artist."
///
/// **Known tradeoff, flagged honestly:** splitting on `-` will also
/// split single artist names that legitimately contain a hyphen (e.g.
/// "Jay-Z" becomes "Jay" + "Z"). This is the literal behavior requested
/// (split on `,`, `-`, `/`) - if this turns out to misgroup real artists
/// in your library, the fix would be to drop `-` from the separator set
/// or special-case known hyphenated names, but that's a product
/// decision, not something to silently guess at here.
List<String> _splitArtistComponents(String raw) {
  final List<String> parts = raw
      .split(RegExp(r'[,\-/]'))
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toList();
  return parts.isEmpty ? <String>[raw.trim()] : parts;
}

/// Runs in a background Isolate. Buckets tracks by each individual
/// artist-name component rather than by the raw credit string - so a
/// track credited "A, B" now appears under both artist "A" and artist
/// "B" (and merges with any other track separately credited just "A"),
/// instead of "A, B" being treated as its own distinct third artist.
List<Artist> _groupArtistsInIsolate(List<TrackHiveModel> tracks) {
  final Map<String, List<TrackHiveModel>> byArtist =
      <String, List<TrackHiveModel>>{};

  for (final TrackHiveModel t in tracks) {
    for (final String component in _splitArtistComponents(t.artist)) {
      byArtist.putIfAbsent(component, () => <TrackHiveModel>[]).add(t);
    }
  }

  return byArtist.entries.map((MapEntry<String, List<TrackHiveModel>> entry) {
    final Set<String> albumIds = entry.value
        .map((TrackHiveModel t) => t.albumId ?? t.album)
        .toSet();
    return Artist(
      name: entry.key,
      trackCount: entry.value.length,
      albumCount: albumIds.length,
    );
  }).toList()
    ..sort((Artist a, Artist b) => a.name.compareTo(b.name));
}

/// Runs in a background Isolate. Android-only caller (see
/// [LibraryBrowseRepositoryImpl.getFolders]).
List<FolderGroup> _groupFoldersInIsolate(List<TrackHiveModel> tracks) {
  final Map<String, int> countsByFolder = <String, int>{};

  for (final TrackHiveModel t in tracks) {
    final int lastSlash = t.filePath.lastIndexOf('/');
    final String folder =
        lastSlash > 0 ? t.filePath.substring(0, lastSlash) : t.filePath;
    countsByFolder[folder] = (countsByFolder[folder] ?? 0) + 1;
  }

  return countsByFolder.entries
      .map(
        (MapEntry<String, int> e) =>
            FolderGroup(folderPath: e.key, trackCount: e.value),
      )
      .toList()
    ..sort(
      (FolderGroup a, FolderGroup b) => a.folderPath.compareTo(b.folderPath),
    );
}
