import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../../core/user/current_user_provider.dart';
import '../datasources/equalizer_preset_local_datasource.dart';
import '../datasources/native_equalizer_datasource.dart';
import '../models/custom_equalizer_preset_hive_model.dart';
import '../../domain/entities/custom_equalizer_preset.dart';
import '../../domain/entities/equalizer_capabilities.dart';
import '../../domain/repositories/equalizer_repository.dart';

class EqualizerRepositoryImpl implements EqualizerRepository {
  const EqualizerRepositoryImpl(
    this._native,
    this._presetLocal,
    this._currentUserProvider,
  );

  final NativeEqualizerDataSource _native;
  final EqualizerPresetLocalDataSource _presetLocal;
  final CurrentUserProvider _currentUserProvider;

  @override
  Future<Result<EqualizerCapabilities>> getCapabilities() async {
    try {
      final Map<Object?, Object?>? raw = await _native.getCapabilities();
      if (raw == null || raw['isSupported'] != true) {
        return const Success<EqualizerCapabilities>(EqualizerCapabilities.unsupported);
      }
      return Success(
        EqualizerCapabilities(
          isSupported: true,
          numberOfBands: raw['numberOfBands'] as int? ?? 0,
          minLevelMillibels: raw['minLevelMillibels'] as int? ?? 0,
          maxLevelMillibels: raw['maxLevelMillibels'] as int? ?? 0,
          centerFrequenciesHz:
              (raw['centerFrequenciesHz'] as List<dynamic>?)?.cast<int>() ?? <int>[],
          nativePresetNames:
              (raw['nativePresetNames'] as List<dynamic>?)?.cast<String>() ?? <String>[],
          bassBoostSupported: raw['bassBoostSupported'] as bool? ?? false,
          virtualizerSupported: raw['virtualizerSupported'] as bool? ?? false,
        ),
      );
    } catch (_) {
      return const Success<EqualizerCapabilities>(EqualizerCapabilities.unsupported);
    }
  }

  @override
  Future<Result<void>> setEnabled({required bool enabled}) =>
      _guarded(() => _native.setEnabled(enabled: enabled));

  @override
  Future<Result<List<int>>> getCurrentBandLevels() async {
    try {
      return Success(await _native.getCurrentBandLevels());
    } catch (_) {
      return const Error<List<int>>(NativeChannelFailure());
    }
  }

  @override
  Future<Result<void>> setBandLevel(int bandIndex, int levelMillibels) =>
      _guarded(() => _native.setBandLevel(bandIndex, levelMillibels));

  @override
  Future<Result<void>> applyNativePreset(int presetIndex) =>
      _guarded(() => _native.applyNativePreset(presetIndex));

  @override
  Future<Result<void>> setBassBoostStrength(int strength0To1000) =>
      _guarded(() => _native.setBassBoostStrength(strength0To1000));

  @override
  Future<Result<void>> setVirtualizerStrength(int strength0To1000) =>
      _guarded(() => _native.setVirtualizerStrength(strength0To1000));

  @override
  Future<Result<void>> resetToFlat() => _guarded(_native.resetToFlat);

  @override
  Future<Result<List<CustomEqualizerPreset>>> getCustomPresets() async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return const Success<List<CustomEqualizerPreset>>(<CustomEqualizerPreset>[]);
    final List<CustomEqualizerPresetHiveModel> models = await _presetLocal.getAll(userId);
    return Success(models.map(_toEntity).toList());
  }

  @override
  Future<Result<void>> saveCustomPreset(String name) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return const Error<void>(AuthFailure());
    try {
      final List<int> currentLevels = await _native.getCurrentBandLevels();
      final CustomEqualizerPresetHiveModel model = CustomEqualizerPresetHiveModel(
        id: '$userId-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        bandLevelsMillibels: currentLevels,
        bassBoostStrength: 0,
        virtualizerStrength: 0,
      );
      await _presetLocal.save(userId, model);
      return const Success<void>(null);
    } catch (_) {
      return const Error<void>(NativeChannelFailure());
    }
  }

  @override
  Future<Result<void>> applyCustomPreset(String presetId) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return const Error<void>(AuthFailure());
    final CustomEqualizerPresetHiveModel? model = await _presetLocal.get(userId, presetId);
    if (model == null) return const Error<void>(CacheFailure());
    return _guarded(
      () => _native.applyBandLevelsAndEffects(
        bandLevelsMillibels: model.bandLevelsMillibels,
        bassBoostStrength: model.bassBoostStrength,
        virtualizerStrength: model.virtualizerStrength,
      ),
    );
  }

  @override
  Future<Result<void>> deleteCustomPreset(String presetId) async {
    final String? userId = await _currentUserProvider.getCurrentUserId();
    if (userId == null) return const Error<void>(AuthFailure());
    await _presetLocal.delete(userId, presetId);
    return const Success<void>(null);
  }

  CustomEqualizerPreset _toEntity(CustomEqualizerPresetHiveModel m) {
    return CustomEqualizerPreset(
      id: m.id,
      name: m.name,
      bandLevelsMillibels: m.bandLevelsMillibels,
      bassBoostStrength: m.bassBoostStrength,
      virtualizerStrength: m.virtualizerStrength,
    );
  }

  Future<Result<void>> _guarded(Future<void> Function() action) async {
    try {
      await action();
      return const Success<void>(null);
    } catch (_) {
      return const Error<void>(NativeChannelFailure());
    }
  }
}
