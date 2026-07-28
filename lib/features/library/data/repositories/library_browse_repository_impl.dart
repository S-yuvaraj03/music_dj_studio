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

    // ===== TEMP DEBUG - remove once artist grouping is verified =====
    // Prints every distinct raw artist string found in your library
    // (before grouping), plus the final grouped result (after
    // grouping) - run the app, reproduce the Artists tab, then copy
    // everything between the two "=====" lines from your terminal /
    // `flutter logs` / Android Studio Logcat and paste it back so
    // mismatches can be diagnosed from your actual data instead of
    // guessing further.
    debugPrint('===== RAW ARTIST STRINGS (before grouping) =====');
    final Set<String> rawArtistStrings =
        tracks.map((TrackHiveModel t) => t.artist).toSet();
    for (final String raw in rawArtistStrings) {
      debugPrint('RAW: "$raw"');
    }
    debugPrint('===== GROUPED ARTISTS (after grouping) =====');
    for (final Artist a in artists) {
      debugPrint('GROUPED: "${a.name}" (tracks: ${a.trackCount})');
    }
    debugPrint('===== END ARTIST DEBUG =====');
    // ===== END TEMP DEBUG =====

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
    final String targetKey = normalizeArtistKey(artistName);
    final List<TrackHiveModel> tracks = await _tracksSource.getAllTracks();

    final List<Track> matches = tracks.where((TrackHiveModel t) {
      for (final String raw in extractRawArtistComponents(t.artist)) {
        final String key = normalizeArtistKey(raw);
        if (key.isEmpty || looksLikeWebsiteNoise(raw, key)) continue;
        if (key == targetKey) return true;
        if (fuzzyArtistMatch(key, targetKey)) return true;
      }
      return false;
    }).map((TrackHiveModel t) => t.toEntity()).toList();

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

/// Normalizes an artist name for **matching/grouping purposes only** -
/// never for display. Lowercases, converts punctuation noise (periods,
/// hyphens, underscores, parentheses) to spaces, strips anything else
/// non-alphanumeric, and collapses whitespace.
///
/// This is what makes "Jay-Z", "Jay Z", and "JAY-Z" all match as the
/// same artist. Deliberately used only as a map *key* - the artist name
/// actually shown in the UI is always one of the original raw strings
/// (see [_groupArtistsInIsolate]), never this normalized form.
String normalizeArtistKey(String artist) {
  return artist
      .toLowerCase()
      .replaceAll(RegExp(r'[._\-()]'), ' ')
      .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Many downloaded/pirated files append a site tag after `" - "` in the
/// artist field - e.g. `"A.R. Rahman - MassTamilan.com"` or
/// `"A.R. Rahman - Mass Tamilan"`. A real multi-artist credit is almost
/// never written with spaces around a bare hyphen (genuine joins use
/// `,`, `&`, `feat.`, etc. - see [extractRawArtistComponents]), so it's
/// safe to treat everything from the first `" - "` onward as site-tag
/// noise and discard it before any further processing.
String stripTrailingSiteTag(String artistField) {
  final int index = artistField.indexOf(' - ');
  if (index == -1) return artistField;
  return artistField.substring(0, index).trim();
}

/// Splits a raw multi-artist credit string into individual raw
/// components (not yet normalized) - e.g. `"A feat. B & C"` becomes
/// `["A", "B", "C"]`.
///
/// First strips a trailing `" - site tag"` (see [stripTrailingSiteTag]),
/// then recognizes commas, semicolons, pipes, ampersands, slashes, and
/// the words feat/ft/featuring/with/x as separators. Deliberately does
/// **not** split on a bare hyphen with no surrounding spaces - hyphens
/// are common *within* a single artist name (e.g. "Jay-Z"), so those
/// are instead treated as punctuation noise by [normalizeArtistKey] for
/// matching, rather than as a multi-artist separator here.
List<String> extractRawArtistComponents(String artistField) {
  final String withoutSiteTag = stripTrailingSiteTag(artistField);
  final RegExp splitRegex = RegExp(
    r'\s*(?:,|;|\||&|/|\bfeat\.?\b|\bft\.?\b|\bfeaturing\b|\bwith\b|\bx\b|\band\b)\s*',
    caseSensitive: false,
  );
  final List<String> parts = withoutSiteTag
      .split(splitRegex)
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toList();
  return parts.isEmpty ? <String>[withoutSiteTag.trim()] : parts;
}

/// Known download-site "branding" that gets embedded in artist tags by
/// piracy sites (common in filenames like "MassTamilan.com - Song
/// Name") - these are not real artists and are filtered out entirely
/// rather than grouped as if they were. Matched against the normalized
/// key, so case/punctuation variants are all caught.
const List<String> _knownNoiseSiteFragments = <String>[
  'masstamilan',
  'isaimini',
  'kuttyweb',
  'tamilwire',
  'tamilrockers',
  'madrasrockers',
  'starmusiq',
  'songspk',
  'djoffice',
  'naasongs',
];

/// A raw artist component is treated as website noise (not a real
/// artist) if it looks like a domain name, or its normalized form
/// matches a known piracy-site fragment. Generic domain detection
/// (`.com`/`.net`/`.in`/etc.) catches sites not on the curated list
/// too, since new piracy sites appear constantly and a fixed list alone
/// would always be one step behind.
bool looksLikeWebsiteNoise(String rawComponent, String normalizedKey) {
  final String lowerRaw = rawComponent.toLowerCase();

  if (lowerRaw.contains('www.')) return true;

  final RegExp domainSuffix = RegExp(
    r'\.(com|net|org|in|info|cc|co|me|biz)\b',
    caseSensitive: false,
  );
  if (domainSuffix.hasMatch(lowerRaw)) return true;

  final String collapsed = normalizedKey.replaceAll(' ', '');
  return _knownNoiseSiteFragments
      .any((String noise) => collapsed == noise.replaceAll(' ', ''));
}

/// Classic edit-distance (Levenshtein) between two strings - used to
/// catch genuine spelling variants like "rahman" vs "rahaman" that
/// punctuation/case normalization alone cannot fix, since they are
/// truly different strings, not just differently formatted ones.
int _levenshteinDistance(String a, String b) {
  final List<List<int>> distances = List<List<int>>.generate(
    a.length + 1,
    (_) => List<int>.filled(b.length + 1, 0),
  );
  for (int i = 0; i <= a.length; i++) distances[i][0] = i;
  for (int j = 0; j <= b.length; j++) distances[0][j] = j;

  for (int i = 1; i <= a.length; i++) {
    for (int j = 1; j <= b.length; j++) {
      final int cost = a[i - 1] == b[j - 1] ? 0 : 1;
      distances[i][j] = <int>[
        distances[i - 1][j] + 1,
        distances[i][j - 1] + 1,
        distances[i - 1][j - 1] + cost,
      ].reduce((int x, int y) => x < y ? x : y);
    }
  }
  return distances[a.length][b.length];
}

/// How many edits two normalized artist keys may differ by and still
/// be considered "probably the same artist, just misspelled once."
/// Conservative on purpose - a 4-letter name has zero tolerance
/// (too risky, could merge two genuinely different short artists);
/// tolerance grows slowly with name length.
///
/// **Known tradeoff, flagged honestly:** fuzzy matching always carries
/// some risk of merging two different artists whose names happen to be
/// close (e.g. two different short names one edit apart). These
/// thresholds are deliberately conservative to minimize that, but if
/// you spot a wrong merge in your library, the fix is to tighten these
/// numbers further (or drop fuzzy matching for names below a higher
/// length floor) - flagging the tradeoff rather than pretending fuzzy
/// matching is risk-free.
int _fuzzyMergeThreshold(int keyLength) {
  if (keyLength <= 4) return 0;
  if (keyLength <= 8) return 1;
  return 2;
}

/// True if [keyA]/[keyB] are close enough (by edit distance, scaled to
/// their length) to be treated as the same artist despite not being
/// exactly equal.
bool fuzzyArtistMatch(String keyA, String keyB) {
  if (keyA == keyB) return true;
  final int maxLen = keyA.length > keyB.length ? keyA.length : keyB.length;
  final int threshold = _fuzzyMergeThreshold(maxLen);
  if (threshold == 0) return false;
  // Cheap length pre-check before the more expensive edit-distance
  // computation - two strings whose lengths already differ by more
  // than the threshold can never be within it.
  if ((keyA.length - keyB.length).abs() > threshold) return false;
  return _levenshteinDistance(keyA, keyB) <= threshold;
}

/// Minimal union-find (disjoint set) used to merge fuzzy-matching
/// artist keys into groups before picking a canonical spelling for
/// each group.
class _UnionFind {
  final Map<String, String> _parent = <String, String>{};

  String find(String x) {
    _parent.putIfAbsent(x, () => x);
    if (_parent[x] != x) _parent[x] = find(_parent[x]!);
    return _parent[x]!;
  }

  void union(String a, String b) {
    final String rootA = find(a);
    final String rootB = find(b);
    if (rootA != rootB) _parent[rootA] = rootB;
  }
}

/// Splits a normalized key into its whitespace-separated words - used
/// only by the prefix-merge pass below, never for display.
List<String> _normalizedWords(String key) =>
    key.split(' ').where((String w) => w.isNotEmpty).toList();

/// True if [shorter]'s words are an exact, in-order, whole-word prefix
/// of [longer]'s words - e.g. `["chinmayi"]` is a prefix of
/// `["chinmayi", "sripaada"]`, but `["arun"]` is **not** a prefix of
/// `["arundhathi"]` (that's a single different word, not a shared
/// leading word) - this is what keeps "Arun" from wrongly merging into
/// "Arundhathi" while still correctly merging "Chinmayi" into
/// "Chinmayi Sripaada".
bool _isStrictWordPrefix(List<String> shorter, List<String> longer) {
  if (shorter.isEmpty || shorter.length >= longer.length) return false;
  for (int i = 0; i < shorter.length; i++) {
    if (shorter[i] != longer[i]) return false;
  }
  return true;
}

/// Runs in a background Isolate. Groups tracks by normalized artist
/// key, filters out website-branding noise, then runs two merge passes:
///
/// 1. **Fuzzy spelling match** ([fuzzyArtistMatch]) - catches genuine
///    misspellings like "A.R. Rahman" vs "A.R.Rahaman".
/// 2. **Unambiguous word-prefix match** ([_isStrictWordPrefix]) - catches
///    the same person credited at different levels of completeness,
///    e.g. "Chinmayi" / "Chinmayi Sripaada" or "G. V. Prakash" /
///    "G. V. Prakash Kumar". Only merges when the shorter name is a
///    prefix of **exactly one** other artist - if it's an ambiguous
///    prefix of more than one different longer name (e.g. real data
///    where "Pradeep" prefixes both "Pradeep Kumar" and "Pradeep
///    Ranganathan" - two different actual people), merging would mean
///    guessing which one is correct, so those are deliberately left
///    separate rather than risking a wrong merge.
List<Artist> _groupArtistsInIsolate(List<TrackHiveModel> tracks) {
  final Map<String, String> displayNameByKey = <String, String>{};
  final Map<String, Map<String, TrackHiveModel>> tracksByKey =
      <String, Map<String, TrackHiveModel>>{};

  for (final TrackHiveModel t in tracks) {
    for (final String rawComponent in extractRawArtistComponents(t.artist)) {
      final String key = normalizeArtistKey(rawComponent);
      if (key.isEmpty) continue;
      if (looksLikeWebsiteNoise(rawComponent, key)) continue;

      displayNameByKey.putIfAbsent(key, () => rawComponent);
      // Keyed by track id (not a plain List) so a track that maps into
      // the same bucket via more than one route (e.g. after fuzzy
      // merging below) is never double-counted.
      (tracksByKey[key] ??= <String, TrackHiveModel>{})[t.id] = t;
    }
  }

  final List<String> keys = tracksByKey.keys.toList();
  final Map<String, List<String>> wordsByKey = <String, List<String>>{
    for (final String k in keys) k: _normalizedWords(k),
  };

  final _UnionFind unionFind = _UnionFind();

  // Pass 1: fuzzy spelling matches.
  for (int i = 0; i < keys.length; i++) {
    for (int j = i + 1; j < keys.length; j++) {
      if (fuzzyArtistMatch(keys[i], keys[j])) {
        unionFind.union(keys[i], keys[j]);
      }
    }
  }

  // Pass 2: unambiguous word-prefix matches.
  for (final String shortKey in keys) {
    final List<String> shortWords = wordsByKey[shortKey]!;
    final List<String> candidates = keys
        .where(
          (String longKey) =>
              longKey != shortKey &&
              _isStrictWordPrefix(shortWords, wordsByKey[longKey]!),
        )
        .toList();

    if (candidates.length == 1) {
      unionFind.union(shortKey, candidates.first);
    }
    // 0 candidates: no relation, leave alone.
    // >1 candidates: ambiguous which one it really belongs to - leave
    // alone rather than guess (this is the "Pradeep" case).
  }

  final Map<String, List<String>> groupsByRoot = <String, List<String>>{};
  for (final String key in keys) {
    groupsByRoot.putIfAbsent(unionFind.find(key), () => <String>[]).add(key);
  }

  final List<Artist> artists = groupsByRoot.values.map((List<String> group) {
    // Canonical spelling: prefer the most *complete* name (more words)
    // first - so "Chinmayi Sripaada" wins over "Chinmayi", and
    // "G. V. Prakash Kumar" wins over "G. V. Prakash". Ties (equal word
    // count, e.g. two pure spelling variants from the fuzzy pass) fall
    // back to whichever has the most tracks.
    group.sort((String a, String b) {
      final int wordCountCompare =
          wordsByKey[b]!.length.compareTo(wordsByKey[a]!.length);
      if (wordCountCompare != 0) return wordCountCompare;
      return tracksByKey[b]!.length.compareTo(tracksByKey[a]!.length);
    });
    final String canonicalKey = group.first;

    final Map<String, TrackHiveModel> mergedTracks = <String, TrackHiveModel>{};
    for (final String key in group) {
      mergedTracks.addAll(tracksByKey[key]!);
    }

    final Set<String> albumIds = mergedTracks.values
        .map((TrackHiveModel t) => t.albumId ?? t.album)
        .toSet();

    return Artist(
      name: displayNameByKey[canonicalKey]!,
      trackCount: mergedTracks.length,
      albumCount: albumIds.length,
    );
  }).toList();

  artists.sort((Artist a, Artist b) => a.name.compareTo(b.name));
  return artists;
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
