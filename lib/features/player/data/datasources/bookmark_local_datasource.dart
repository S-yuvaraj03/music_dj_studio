import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/player/data/models/bookmark_hive_model.dart';

String _boxNameForUser(String userId) => 'bookmarks_$userId';

class BookmarkLocalDataSource {
  const BookmarkLocalDataSource();

  Future<Box<BookmarkHiveModel>> _box(String userId) =>
      Hive.openBox<BookmarkHiveModel>(_boxNameForUser(userId));

  Future<void> save(String userId, BookmarkHiveModel bookmark) async {
    final Box<BookmarkHiveModel> box = await _box(userId);
    await box.put(bookmark.id, bookmark);
  }

  Future<List<BookmarkHiveModel>> getForTrack(
    String userId,
    String trackId,
  ) async {
    final Box<BookmarkHiveModel> box = await _box(userId);
    return box.values
        .where((BookmarkHiveModel b) => b.trackId == trackId)
        .toList();
  }

  Future<void> delete(String userId, String bookmarkId) async {
    final Box<BookmarkHiveModel> box = await _box(userId);
    await box.delete(bookmarkId);
  }
}
