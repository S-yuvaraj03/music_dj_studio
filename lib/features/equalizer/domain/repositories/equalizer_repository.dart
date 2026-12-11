import '../../../../core/error/result.dart';
import '../entities/custom_equalizer_preset.dart';
import '../entities/equalizer_capabilities.dart';

abstract interface class EqualizerRepository {
  Future<Result<EqualizerCapabilities>> getCapabilities();
  Future<Result<void>> setEnabled({required bool enabled});
  Future<Result<List<int>>> getCurrentBandLevels();
  Future<Result<void>> setBandLevel(int bandIndex, int levelMillibels);
  Future<Result<void>> applyNativePreset(int presetIndex);
  Future<Result<void>> setBassBoostStrength(int strength0To1000);
  Future<Result<void>> setVirtualizerStrength(int strength0To1000);
  Future<Result<void>> resetToFlat();
  Future<Result<List<CustomEqualizerPreset>>> getCustomPresets();
  Future<Result<void>> saveCustomPreset(String name);
  Future<Result<void>> applyCustomPreset(String presetId);
  Future<Result<void>> deleteCustomPreset(String presetId);
}
