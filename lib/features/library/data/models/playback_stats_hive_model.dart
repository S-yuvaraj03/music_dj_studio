import 'package:hive_ce/hive.dart';

/// Hive type ID `5` - reserved for playback stats. IDs 0-4 already
/// taken. **Next available: 6.**
const int playbackStatsHiveTypeId = 5;

class PlaybackStatsHiveModel {
  const PlaybackStatsHiveModel({
    required this.trackId,
    required this.playCount,
    required this.lastPlayedAtEpochMs,
  });

  final String trackId;
  final int playCount;
  final int lastPlayedAtEpochMs;

  PlaybackStatsHiveModel incremented() {
    return PlaybackStatsHiveModel(
      trackId: trackId,
      playCount: playCount + 1,
      lastPlayedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

class PlaybackStatsHiveAdapter extends TypeAdapter<PlaybackStatsHiveModel> {
  @override
  final int typeId = playbackStatsHiveTypeId;

  @override
  PlaybackStatsHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return PlaybackStatsHiveModel(
      trackId: fields[0] as String,
      playCount: fields[1] as int,
      lastPlayedAtEpochMs: fields[2] as int,
    );
  }

  @override
  void write(BinaryWriter writer, PlaybackStatsHiveModel obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.trackId)
      ..writeByte(1)
      ..write(obj.playCount)
      ..writeByte(2)
      ..write(obj.lastPlayedAtEpochMs);
  }
}
