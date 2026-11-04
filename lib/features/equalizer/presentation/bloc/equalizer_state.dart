import 'package:equatable/equatable.dart';
import '../../domain/entities/custom_equalizer_preset.dart';
import '../../domain/entities/equalizer_capabilities.dart';

class EqualizerState extends Equatable {
  const EqualizerState({
    this.isLoading = true,
    this.capabilities = EqualizerCapabilities.unsupported,
    this.isEnabled = true,
    this.bandLevelsMillibels = const <int>[],
    this.bassBoostStrength = 0,
    this.virtualizerStrength = 0,
    this.customPresets = const <CustomEqualizerPreset>[],
  });

  final bool isLoading;
  final EqualizerCapabilities capabilities;
  final bool isEnabled;
  final List<int> bandLevelsMillibels;
  final int bassBoostStrength;
  final int virtualizerStrength;
  final List<CustomEqualizerPreset> customPresets;

  EqualizerState copyWith({
    bool? isLoading,
    EqualizerCapabilities? capabilities,
    bool? isEnabled,
    List<int>? bandLevelsMillibels,
    int? bassBoostStrength,
    int? virtualizerStrength,
    List<CustomEqualizerPreset>? customPresets,
  }) {
    return EqualizerState(
      isLoading: isLoading ?? this.isLoading,
      capabilities: capabilities ?? this.capabilities,
      isEnabled: isEnabled ?? this.isEnabled,
      bandLevelsMillibels: bandLevelsMillibels ?? this.bandLevelsMillibels,
      bassBoostStrength: bassBoostStrength ?? this.bassBoostStrength,
      virtualizerStrength: virtualizerStrength ?? this.virtualizerStrength,
      customPresets: customPresets ?? this.customPresets,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isLoading,
        capabilities,
        isEnabled,
        bandLevelsMillibels,
        bassBoostStrength,
        virtualizerStrength,
        customPresets,
      ];
}
