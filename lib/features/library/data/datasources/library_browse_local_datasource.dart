import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/library/data/models/album_override_hive_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String albumOverridesBoxName = 'album_overrides';
const String recentSearchesBoxName = 'recent_searches';
const String recentSearchesKey = 'queries';
const String useGridViewPrefKey = 'library_use_grid_view';

/// Maximum recent searches kept - oldest entries drop off the list.
const int maxRecentSearches = 10;

class LibraryBrowseLocalDataSource {
  const LibraryBrowseLocalDataSource();

  Future<Box<AlbumOverrideHiveModel>> _overridesBox() =>
      Hive.openBox<AlbumOverrideHiveModel>(albumOverridesBoxName);

  Future<Box<dynamic>> _searchesBox() =>
      Hive.openBox<dynamic>(recentSearchesBoxName);

  Future<Map<String, AlbumOverrideHiveModel>> getAllOverrides() async {
    final Box<AlbumOverrideHiveModel> box = await _overridesBox();
    return <String, AlbumOverrideHiveModel>{
      for (final String key in box.keys.cast<String>()) key: box.get(key)!,
    };
  }

  Future<void> saveOverride(AlbumOverrideHiveModel override) async {
    final Box<AlbumOverrideHiveModel> box = await _overridesBox();
    await box.put(override.albumId, override);
  }

  Future<List<String>> getRecentSearches() async {
    final Box<dynamic> box = await _searchesBox();
    final List<dynamic>? stored =
        box.get(recentSearchesKey) as List<dynamic>?;
    return stored?.cast<String>() ?? <String>[];
  }

  Future<void> addRecentSearch(String query) async {
    final Box<dynamic> box = await _searchesBox();
    final List<String> current = await getRecentSearches();

    final String trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final List<String> updated = <String>[
      trimmed,
      ...current.where(
        (String q) => q.toLowerCase() != trimmed.toLowerCase(),
      ),
    ].take(maxRecentSearches).toList();

    await box.put(recentSearchesKey, updated);
  }

  Future<void> clearRecentSearches() async {
    final Box<dynamic> box = await _searchesBox();
    await box.delete(recentSearchesKey);
  }

  Future<bool> getUseGridView() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    // Grid is the default view, matching Document 2's UI vision.
    return prefs.getBool(useGridViewPrefKey) ?? true;
  }

  Future<void> setUseGridView(bool useGrid) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(useGridViewPrefKey, useGrid);
  }
}
