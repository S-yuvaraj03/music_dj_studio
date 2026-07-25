import 'package:hive_ce/hive.dart';

/// Hive type ID `6` - reserved for Bookmark. IDs `0`-`5` already taken
/// (UserProfile, Track, AlbumOverride, Playlist, FavoriteTrack,
/// PlaybackStats). **Next available: 7.**
const int bookmarkHiveTypeId = 6;

class BookmarkHiveModel {
  const BookmarkHiveModel({
    required this.id,
    required this.trackId,
    required this.positionMs,
    required this.createdAtEpochMs,
    this.label,
  });

  final String id;
  final String trackId;
  final int positionMs;
  final String? label;
  final int createdAtEpochMs;
}

class BookmarkHiveAdapter extends TypeAdapter<BookmarkHiveModel> {
  @override
  final int typeId = bookmarkHiveTypeId;

  @override
  BookmarkHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return BookmarkHiveModel(
      id: fields[0] as String,
      trackId: fields[1] as String,
      positionMs: fields[2] as int,
      label: fields[3] as String?,
      createdAtEpochMs: fields[4] as int,
    );
  }

  @override
  void write(BinaryWriter writer, BookmarkHiveModel obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.trackId)
      ..writeByte(2)
      ..write(obj.positionMs)
      ..writeByte(3)
      ..write(obj.label)
      ..writeByte(4)
      ..write(obj.createdAtEpochMs);
  }
}
