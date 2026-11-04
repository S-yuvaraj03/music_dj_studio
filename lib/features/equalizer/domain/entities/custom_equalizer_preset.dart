import 'package:equatable/equatable.dart';

class CustomEqualizerPreset extends Equatable {
  const CustomEqualizerPreset({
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

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        bandLevelsMillibels,
        bassBoostStrength,
        virtualizerStrength,
      ];
}
