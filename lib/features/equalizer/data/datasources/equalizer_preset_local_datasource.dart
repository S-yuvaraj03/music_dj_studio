import 'package:hive_ce/hive.dart';
import '../models/custom_equalizer_preset_hive_model.dart';

String _boxNameForUser(String userId) => 'equalizer_presets_$userId';

class EqualizerPresetLocalDataSource {
  const EqualizerPresetLocalDataSource();

  Future<Box<CustomEqualizerPresetHiveModel>> _box(String userId) =>
      Hive.openBox<CustomEqualizerPresetHiveModel>(_boxNameForUser(userId));

  Future<List<CustomEqualizerPresetHiveModel>> getAll(String userId) async {
    final Box<CustomEqualizerPresetHiveModel> box = await _box(userId);
    return box.values.toList();
  }

  Future<void> save(String userId, CustomEqualizerPresetHiveModel preset) async {
    final Box<CustomEqualizerPresetHiveModel> box = await _box(userId);
    await box.put(preset.id, preset);
  }

  Future<CustomEqualizerPresetHiveModel?> get(String userId, String presetId) async {
    final Box<CustomEqualizerPresetHiveModel> box = await _box(userId);
    return box.get(presetId);
  }

  Future<void> delete(String userId, String presetId) async {
    final Box<CustomEqualizerPresetHiveModel> box = await _box(userId);
    await box.delete(presetId);
  }
}
