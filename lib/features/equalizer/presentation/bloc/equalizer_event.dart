import 'package:equatable/equatable.dart';

sealed class EqualizerEvent extends Equatable {
  const EqualizerEvent();
  @override
  List<Object?> get props => <Object?>[];
}

final class EqualizerInitializeRequested extends EqualizerEvent {
  const EqualizerInitializeRequested();
}

final class EqualizerToggled extends EqualizerEvent {
  const EqualizerToggled({required this.enabled});
  final bool enabled;
  @override
  List<Object?> get props => <Object?>[enabled];
}

final class EqualizerBandLevelChanged extends EqualizerEvent {
  const EqualizerBandLevelChanged({required this.bandIndex, required this.levelMillibels});
  final int bandIndex;
  final int levelMillibels;
  @override
  List<Object?> get props => <Object?>[bandIndex, levelMillibels];
}

final class EqualizerNativePresetSelected extends EqualizerEvent {
  const EqualizerNativePresetSelected(this.presetIndex);
  final int presetIndex;
  @override
  List<Object?> get props => <Object?>[presetIndex];
}

final class EqualizerBassBoostChanged extends EqualizerEvent {
  const EqualizerBassBoostChanged(this.strength0To1000);
  final int strength0To1000;
  @override
  List<Object?> get props => <Object?>[strength0To1000];
}

final class EqualizerVirtualizerChanged extends EqualizerEvent {
  const EqualizerVirtualizerChanged(this.strength0To1000);
  final int strength0To1000;
  @override
  List<Object?> get props => <Object?>[strength0To1000];
}

final class EqualizerResetRequested extends EqualizerEvent {
  const EqualizerResetRequested();
}

final class EqualizerCustomPresetSaved extends EqualizerEvent {
  const EqualizerCustomPresetSaved(this.name);
  final String name;
  @override
  List<Object?> get props => <Object?>[name];
}

final class EqualizerCustomPresetApplied extends EqualizerEvent {
  const EqualizerCustomPresetApplied(this.presetId);
  final String presetId;
  @override
  List<Object?> get props => <Object?>[presetId];
}

final class EqualizerCustomPresetDeleted extends EqualizerEvent {
  const EqualizerCustomPresetDeleted(this.presetId);
  final String presetId;
  @override
  List<Object?> get props => <Object?>[presetId];
}
