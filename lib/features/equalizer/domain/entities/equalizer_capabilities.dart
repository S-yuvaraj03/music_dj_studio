import 'package:equatable/equatable.dart';

class EqualizerCapabilities extends Equatable {
  const EqualizerCapabilities({
    required this.isSupported,
    required this.numberOfBands,
    required this.minLevelMillibels,
    required this.maxLevelMillibels,
    required this.centerFrequenciesHz,
    required this.nativePresetNames,
    required this.bassBoostSupported,
    required this.virtualizerSupported,
  });

  final bool isSupported;
  final int numberOfBands;
  final int minLevelMillibels;
  final int maxLevelMillibels;
  final List<int> centerFrequenciesHz;
  final List<String> nativePresetNames;
  final bool bassBoostSupported;
  final bool virtualizerSupported;

  static const EqualizerCapabilities unsupported = EqualizerCapabilities(
    isSupported: false,
    numberOfBands: 0,
    minLevelMillibels: 0,
    maxLevelMillibels: 0,
    centerFrequenciesHz: <int>[],
    nativePresetNames: <String>[],
    bassBoostSupported: false,
    virtualizerSupported: false,
  );

  @override
  List<Object?> get props => <Object?>[
        isSupported,
        numberOfBands,
        minLevelMillibels,
        maxLevelMillibels,
        centerFrequenciesHz,
        nativePresetNames,
        bassBoostSupported,
        virtualizerSupported,
      ];
}
