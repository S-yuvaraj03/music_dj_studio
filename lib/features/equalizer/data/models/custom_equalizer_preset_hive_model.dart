import 'package:hive_ce/hive.dart';

const int customEqualizerPresetHiveTypeId = 7;

class CustomEqualizerPresetHiveModel {
  const CustomEqualizerPresetHiveModel({
    required this.id,
    required this.name,
    required this.bandLevelsMillibels,
    required this.bassBoostStrength,
    required this.virtualizerStrength,
  });

  final String id;
  final String name;
  final List<int> bandLevelsMillibels;
  final int bassBoostStrength;
  final int virtualizerStrength;
}

class CustomEqualizerPresetHiveAdapter extends TypeAdapter<CustomEqualizerPresetHiveModel> {
  @override
  final int typeId = customEqualizerPresetHiveTypeId;

  @override
  CustomEqualizerPresetHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return CustomEqualizerPresetHiveModel(
      id: fields[0] as String,
      name: fields[1] as String,
      bandLevelsMillibels: (fields[2] as List<dynamic>).cast<int>(),
      bassBoostStrength: fields[3] as int,
      virtualizerStrength: fields[4] as int,
    );
  }

  @override
  void write(BinaryWriter writer, CustomEqualizerPresetHiveModel obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.bandLevelsMillibels)
      ..writeByte(3)
      ..write(obj.bassBoostStrength)
      ..writeByte(4)
      ..write(obj.virtualizerStrength);
  }
}
