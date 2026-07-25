import 'package:hive_ce/hive.dart';

/// Hive type ID `4` - reserved for favorite-track markers. IDs 0-3
/// already taken. **Next available: 5.**
const int favoriteTrackHiveTypeId = 4;

/// A minimal marker record - just the trackId and when it was
/// favorited. No track metadata duplicated here; the Library feature's
/// existing Track cache remains the single source of truth for song
/// details.
class FavoriteTrackHiveModel {
  const FavoriteTrackHiveModel({
    required this.trackId,
    required this.favoritedAtEpochMs,
  });

  final String trackId;
  final int favoritedAtEpochMs;
}

class FavoriteTrackHiveAdapter extends TypeAdapter<FavoriteTrackHiveModel> {
  @override
  final int typeId = favoriteTrackHiveTypeId;

  @override
  FavoriteTrackHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return FavoriteTrackHiveModel(
      trackId: fields[0] as String,
      favoritedAtEpochMs: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, FavoriteTrackHiveModel obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.trackId)
      ..writeByte(1)
      ..write(obj.favoritedAtEpochMs);
  }
}
