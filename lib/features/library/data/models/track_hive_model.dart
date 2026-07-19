import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';

/// Hive type ID `1` - reserved permanently for Track. Type ID `0` is
/// reserved for the Auth feature's cached-profile model (Day 3). Track
/// the next free ID here as new Hive models are added: **next available: 2**.
const int trackHiveTypeId = 1;

class TrackHiveModel {
  const TrackHiveModel({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    required this.filePath,
    required this.dateModifiedEpochMs,
    this.albumId,
    this.albumArtUri,
  });

  factory TrackHiveModel.fromEntity(Track entity) {
    return TrackHiveModel(
      id: entity.id,
      title: entity.title,
      artist: entity.artist,
      album: entity.album,
      albumId: entity.albumId,
      durationMs: entity.durationMs,
      filePath: entity.filePath,
      albumArtUri: entity.albumArtUri,
      dateModifiedEpochMs: entity.dateModifiedEpochMs,
    );
  }

  final String id;
  final String title;
  final String artist;
  final String album;
  final String? albumId;
  final int durationMs;
  final String filePath;
  final String? albumArtUri;
  final int dateModifiedEpochMs;

  Track toEntity() {
    return Track(
      id: id,
      title: title,
      artist: artist,
      album: album,
      albumId: albumId,
      durationMs: durationMs,
      filePath: filePath,
      albumArtUri: albumArtUri,
      dateModifiedEpochMs: dateModifiedEpochMs,
    );
  }
}

class TrackHiveAdapter extends TypeAdapter<TrackHiveModel> {
  @override
  final int typeId = trackHiveTypeId;

  @override
  TrackHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return TrackHiveModel(
      id: fields[0] as String,
      title: fields[1] as String,
      artist: fields[2] as String,
      album: fields[3] as String,
      albumId: fields[4] as String?,
      durationMs: fields[5] as int,
      filePath: fields[6] as String,
      albumArtUri: fields[7] as String?,
      dateModifiedEpochMs: fields[8] as int,
    );
  }

  @override
  void write(BinaryWriter writer, TrackHiveModel obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.artist)
      ..writeByte(3)
      ..write(obj.album)
      ..writeByte(4)
      ..write(obj.albumId)
      ..writeByte(5)
      ..write(obj.durationMs)
      ..writeByte(6)
      ..write(obj.filePath)
      ..writeByte(7)
      ..write(obj.albumArtUri)
      ..writeByte(8)
      ..write(obj.dateModifiedEpochMs);
  }
}
