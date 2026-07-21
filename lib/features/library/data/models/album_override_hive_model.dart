import 'package:hive_ce/hive.dart';

/// Hive type ID `2` - reserved for album overrides. IDs `0` (Auth
/// profile) and `1` (Track) are already taken. **Next available: 3.**
const int albumOverrideHiveTypeId = 2;

/// Stores only what the user has customized about an album - never the
/// album's original scanned data. If no override exists for an
/// `albumId`, the repository falls back to the scanned name/order.
class AlbumOverrideHiveModel {
  const AlbumOverrideHiveModel({
    required this.albumId,
    this.customName,
    this.displayOrder,
  });

  final String albumId;
  final String? customName;
  final int? displayOrder;

  AlbumOverrideHiveModel copyWith({
    String? customName,
    int? displayOrder,
  }) {
    return AlbumOverrideHiveModel(
      albumId: albumId,
      customName: customName ?? this.customName,
      displayOrder: displayOrder ?? this.displayOrder,
    );
  }
}

class AlbumOverrideHiveAdapter extends TypeAdapter<AlbumOverrideHiveModel> {
  @override
  final int typeId = albumOverrideHiveTypeId;

  @override
  AlbumOverrideHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return AlbumOverrideHiveModel(
      albumId: fields[0] as String,
      customName: fields[1] as String?,
      displayOrder: fields[2] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, AlbumOverrideHiveModel obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.albumId)
      ..writeByte(1)
      ..write(obj.customName)
      ..writeByte(2)
      ..write(obj.displayOrder);
  }
}
