import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/playlists/domain/entities/playlist.dart';

/// Hive type ID `3` - reserved for Playlist. IDs 0-2 already taken
/// (UserProfile, Track, AlbumOverride). **Next available: 4.**
const int playlistHiveTypeId = 3;

class PlaylistHiveModel {
  const PlaylistHiveModel({
    required this.id,
    required this.name,
    required this.trackIds,
    required this.isFavorite,
    required this.displayOrder,
    required this.createdAtEpochMs,
  });

  factory PlaylistHiveModel.fromEntity(Playlist entity) {
    return PlaylistHiveModel(
      id: entity.id,
      name: entity.name,
      trackIds: entity.trackIds,
      isFavorite: entity.isFavorite,
      displayOrder: entity.displayOrder,
      createdAtEpochMs: entity.createdAtEpochMs,
    );
  }

  final String id;
  final String name;
  final List<String> trackIds;
  final bool isFavorite;
  final int displayOrder;
  final int createdAtEpochMs;

  Playlist toEntity() {
    return Playlist(
      id: id,
      name: name,
      trackIds: trackIds,
      isFavorite: isFavorite,
      displayOrder: displayOrder,
      createdAtEpochMs: createdAtEpochMs,
    );
  }

  PlaylistHiveModel copyWith({
    String? name,
    List<String>? trackIds,
    bool? isFavorite,
    int? displayOrder,
  }) {
    return PlaylistHiveModel(
      id: id,
      name: name ?? this.name,
      trackIds: trackIds ?? this.trackIds,
      isFavorite: isFavorite ?? this.isFavorite,
      displayOrder: displayOrder ?? this.displayOrder,
      createdAtEpochMs: createdAtEpochMs,
    );
  }
}

class PlaylistHiveAdapter extends TypeAdapter<PlaylistHiveModel> {
  @override
  final int typeId = playlistHiveTypeId;

  @override
  PlaylistHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return PlaylistHiveModel(
      id: fields[0] as String,
      name: fields[1] as String,
      trackIds: (fields[2] as List<dynamic>).cast<String>(),
      isFavorite: fields[3] as bool,
      displayOrder: fields[4] as int,
      createdAtEpochMs: fields[5] as int,
    );
  }

  @override
  void write(BinaryWriter writer, PlaylistHiveModel obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.trackIds)
      ..writeByte(3)
      ..write(obj.isFavorite)
      ..writeByte(4)
      ..write(obj.displayOrder)
      ..writeByte(5)
      ..write(obj.createdAtEpochMs);
  }
}
