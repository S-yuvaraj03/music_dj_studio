import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/custom_equalizer_preset.dart';
import '../../domain/entities/equalizer_capabilities.dart';
import '../../domain/usecases/apply_custom_preset_usecase.dart';
import '../../domain/usecases/apply_native_preset_usecase.dart';
import '../../domain/usecases/delete_custom_preset_usecase.dart';
import '../../domain/usecases/get_current_band_levels_usecase.dart';
import '../../domain/usecases/get_custom_presets_usecase.dart';
import '../../domain/usecases/get_equalizer_capabilities_usecase.dart';
import '../../domain/usecases/reset_equalizer_to_flat_usecase.dart';
import '../../domain/usecases/save_custom_preset_usecase.dart';
import '../../domain/usecases/set_band_level_usecase.dart';
import '../../domain/usecases/set_bass_boost_strength_usecase.dart';
import '../../domain/usecases/set_equalizer_enabled_usecase.dart';
import '../../domain/usecases/set_virtualizer_strength_usecase.dart';
import 'equalizer_event.dart';
import 'equalizer_state.dart';

class EqualizerBloc extends Bloc<EqualizerEvent, EqualizerState> {
  EqualizerBloc({
    required GetEqualizerCapabilitiesUseCase getCapabilities,
    required SetEqualizerEnabledUseCase setEnabled,
    required GetCurrentBandLevelsUseCase getCurrentBandLevels,
    required SetBandLevelUseCase setBandLevel,
    required ApplyNativePresetUseCase applyNativePreset,
    required SetBassBoostStrengthUseCase setBassBoostStrength,
    required SetVirtualizerStrengthUseCase setVirtualizerStrength,
    required ResetEqualizerToFlatUseCase resetToFlat,
    required GetCustomPresetsUseCase getCustomPresets,
    required SaveCustomPresetUseCase saveCustomPreset,
    required ApplyCustomPresetUseCase applyCustomPreset,
    required DeleteCustomPresetUseCase deleteCustomPreset,
  })  : _getCapabilities = getCapabilities,
        _setEnabled = setEnabled,
        _getCurrentBandLevels = getCurrentBandLevels,
        _setBandLevel = setBandLevel,
        _applyNativePreset = applyNativePreset,
        _setBassBoostStrength = setBassBoostStrength,
        _setVirtualizerStrength = setVirtualizerStrength,
        _resetToFlat = resetToFlat,
        _getCustomPresets = getCustomPresets,
        _saveCustomPreset = saveCustomPreset,
        _applyCustomPreset = applyCustomPreset,
        _deleteCustomPreset = deleteCustomPreset,
        super(const EqualizerState()) {
    on<EqualizerInitializeRequested>(_onInitialize);
    on<EqualizerToggled>(_onToggled);
    on<EqualizerBandLevelChanged>(_onBandLevelChanged);
    on<EqualizerNativePresetSelected>(_onNativePresetSelected);
    on<EqualizerBassBoostChanged>(_onBassBoostChanged);
    on<EqualizerVirtualizerChanged>(_onVirtualizerChanged);
    on<EqualizerResetRequested>(_onResetRequested);
    on<EqualizerCustomPresetSaved>(_onCustomPresetSaved);
    on<EqualizerCustomPresetApplied>(_onCustomPresetApplied);
    on<EqualizerCustomPresetDeleted>(_onCustomPresetDeleted);
  }

  final GetEqualizerCapabilitiesUseCase _getCapabilities;
  final SetEqualizerEnabledUseCase _setEnabled;
  final GetCurrentBandLevelsUseCase _getCurrentBandLevels;
  final SetBandLevelUseCase _setBandLevel;
  final ApplyNativePresetUseCase _applyNativePreset;
  final SetBassBoostStrengthUseCase _setBassBoostStrength;
  final SetVirtualizerStrengthUseCase _setVirtualizerStrength;
  final ResetEqualizerToFlatUseCase _resetToFlat;
  final GetCustomPresetsUseCase _getCustomPresets;
  final SaveCustomPresetUseCase _saveCustomPreset;
  final ApplyCustomPresetUseCase _applyCustomPreset;
  final DeleteCustomPresetUseCase _deleteCustomPreset;

  Future<void> _onInitialize(EqualizerInitializeRequested event, Emitter<EqualizerState> emit) async {
    emit(state.copyWith(isLoading: true));
    final EqualizerCapabilities capabilities =
        (await _getCapabilities(const NoParams())).valueOrNull ?? EqualizerCapabilities.unsupported;
    if (!capabilities.isSupported) {
      emit(state.copyWith(isLoading: false, capabilities: capabilities));
      return;
    }
    final List<int> levels = (await _getCurrentBandLevels(const NoParams())).valueOrNull ?? <int>[];
    final List<CustomEqualizerPreset> presets =
        (await _getCustomPresets(const NoParams())).valueOrNull ?? <CustomEqualizerPreset>[];
    emit(state.copyWith(
      isLoading: false,
      capabilities: capabilities,
      bandLevelsMillibels: levels,
      customPresets: presets,
    ));
  }

  Future<void> _onToggled(EqualizerToggled event, Emitter<EqualizerState> emit) async {
    await _setEnabled(SetEqualizerEnabledParams(enabled: event.enabled));
    emit(state.copyWith(isEnabled: event.enabled));
  }

  Future<void> _onBandLevelChanged(EqualizerBandLevelChanged event, Emitter<EqualizerState> emit) async {
    final List<int> updated = List<int>.of(state.bandLevelsMillibels);
    if (event.bandIndex < updated.length) {
      updated[event.bandIndex] = event.levelMillibels;
    }
    emit(state.copyWith(bandLevelsMillibels: updated));
    await _setBandLevel(SetBandLevelParams(bandIndex: event.bandIndex, levelMillibels: event.levelMillibels));
  }

  Future<void> _onNativePresetSelected(EqualizerNativePresetSelected event, Emitter<EqualizerState> emit) async {
    await _applyNativePreset(ApplyNativePresetParams(event.presetIndex));
    final List<int> levels = (await _getCurrentBandLevels(const NoParams())).valueOrNull ?? state.bandLevelsMillibels;
    emit(state.copyWith(bandLevelsMillibels: levels));
  }

  Future<void> _onBassBoostChanged(EqualizerBassBoostChanged event, Emitter<EqualizerState> emit) async {
    emit(state.copyWith(bassBoostStrength: event.strength0To1000));
    await _setBassBoostStrength(SetBassBoostStrengthParams(event.strength0To1000));
  }

  Future<void> _onVirtualizerChanged(EqualizerVirtualizerChanged event, Emitter<EqualizerState> emit) async {
    emit(state.copyWith(virtualizerStrength: event.strength0To1000));
    await _setVirtualizerStrength(SetVirtualizerStrengthParams(event.strength0To1000));
  }

  Future<void> _onResetRequested(EqualizerResetRequested event, Emitter<EqualizerState> emit) async {
    await _resetToFlat(const NoParams());
    final List<int> flatLevels = List<int>.filled(state.capabilities.numberOfBands, 0);
    emit(state.copyWith(bandLevelsMillibels: flatLevels, bassBoostStrength: 0, virtualizerStrength: 0));
  }

  Future<void> _onCustomPresetSaved(EqualizerCustomPresetSaved event, Emitter<EqualizerState> emit) async {
    await _saveCustomPreset(SaveCustomPresetParams(event.name));
    final List<CustomEqualizerPreset> presets =
        (await _getCustomPresets(const NoParams())).valueOrNull ?? state.customPresets;
    emit(state.copyWith(customPresets: presets));
  }

  Future<void> _onCustomPresetApplied(EqualizerCustomPresetApplied event, Emitter<EqualizerState> emit) async {
    final Result<void> result = await _applyCustomPreset(ApplyCustomPresetParams(event.presetId));
    if (result.isSuccess) {
      final List<int> levels = (await _getCurrentBandLevels(const NoParams())).valueOrNull ?? state.bandLevelsMillibels;
      final CustomEqualizerPreset applied = state.customPresets.firstWhere(
        (CustomEqualizerPreset p) => p.id == event.presetId,
        orElse: () => CustomEqualizerPreset(
          id: event.presetId,
          name: '',
          bandLevelsMillibels: levels,
          bassBoostStrength: state.bassBoostStrength,
          virtualizerStrength: state.virtualizerStrength,
        ),
      );
      emit(state.copyWith(
        bandLevelsMillibels: levels,
        bassBoostStrength: applied.bassBoostStrength,
        virtualizerStrength: applied.virtualizerStrength,
      ));
    }
  }

  Future<void> _onCustomPresetDeleted(EqualizerCustomPresetDeleted event, Emitter<EqualizerState> emit) async {
    await _deleteCustomPreset(DeleteCustomPresetParams(event.presetId));
    final List<CustomEqualizerPreset> updated =
        state.customPresets.where((CustomEqualizerPreset p) => p.id != event.presetId).toList();
    emit(state.copyWith(customPresets: updated));
  }
}
