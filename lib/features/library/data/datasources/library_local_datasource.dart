import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/library/data/models/track_hive_model.dart';

const String tracksBoxName = 'library_tracks';

class LibraryLocalDataSource {
  const LibraryLocalDataSource();

  Future<Box<TrackHiveModel>> _box() =>
      Hive.openBox<TrackHiveModel>(tracksBoxName);

  Future<List<TrackHiveModel>> getAllTracks() async {
    final Box<TrackHiveModel> box = await _box();
    return box.values.toList();
  }

  /// Writes [scannedTracks] to storage.
  ///
  /// When [incremental] is true, only tracks that are new or whose
  /// [TrackHiveModel.dateModifiedEpochMs] changed since the cached copy
  /// are written, and any cached track whose [TrackHiveModel.id] is no
  /// longer present in [scannedTracks] is removed (handles deleted
  /// files). When false, the box is cleared and fully repopulated.
  ///
  /// Returns the number of tracks actually added or updated.
  Future<int> upsertTracks(
    List<TrackHiveModel> scannedTracks, {
    required bool incremental,
  }) async {
    final Box<TrackHiveModel> box = await _box();

    if (!incremental) {
      await box.clear();
      final Map<String, TrackHiveModel> allEntries = <String, TrackHiveModel>{
        for (final TrackHiveModel t in scannedTracks) t.id: t,
      };
      await box.putAll(allEntries);
      return scannedTracks.length;
    }

    final Set<String> scannedIds =
        scannedTracks.map((TrackHiveModel t) => t.id).toSet();

    // Prune tracks that no longer exist on disk.
    final List<String> staleKeys = box.keys
        .cast<String>()
        .where((String key) => !scannedIds.contains(key))
        .toList();
    if (staleKeys.isNotEmpty) await box.deleteAll(staleKeys);

    // Only write entries that are new or changed - unchanged entries are
    // skipped entirely, which is what makes incremental rescans fast.
    final Map<String, TrackHiveModel> toWrite = <String, TrackHiveModel>{};
    for (final TrackHiveModel scanned in scannedTracks) {
      final TrackHiveModel? cached = box.get(scanned.id);
      final bool isNewOrChanged = cached == null ||
          cached.dateModifiedEpochMs != scanned.dateModifiedEpochMs;
      if (isNewOrChanged) toWrite[scanned.id] = scanned;
    }

    if (toWrite.isNotEmpty) await box.putAll(toWrite);
    return toWrite.length;
  }
}
