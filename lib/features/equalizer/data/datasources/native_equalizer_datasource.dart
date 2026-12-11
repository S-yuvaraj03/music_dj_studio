import 'package:flutter/services.dart';

const String equalizerMethodChannelName = 'com.musicdjstudio/equalizer';

class NativeEqualizerDataSource {
  const NativeEqualizerDataSource();

  static const MethodChannel _channel = MethodChannel(equalizerMethodChannelName);

  Future<Map<Object?, Object?>?> getCapabilities() =>
      _channel.invokeMapMethod<Object?, Object?>('getCapabilities');

  Future<void> setEnabled({required bool enabled}) => _channel.invokeMethod<void>(
        'setEnabled',
        <String, dynamic>{'enabled': enabled},
      );

  Future<List<int>> getCurrentBandLevels() async {
    final List<dynamic>? result =
        await _channel.invokeMethod<List<dynamic>>('getCurrentBandLevels');
    return result?.cast<int>() ?? <int>[];
  }

  Future<void> setBandLevel(int bandIndex, int levelMillibels) =>
      _channel.invokeMethod<void>('setBandLevel', <String, dynamic>{
        'bandIndex': bandIndex,
        'levelMillibels': levelMillibels,
      });

  Future<void> applyNativePreset(int presetIndex) =>
      _channel.invokeMethod<void>('applyNativePreset', <String, dynamic>{
        'presetIndex': presetIndex,
      });

  Future<void> setBassBoostStrength(int strength) =>
      _channel.invokeMethod<void>('setBassBoostStrength', <String, dynamic>{
        'strength': strength,
      });

  Future<void> setVirtualizerStrength(int strength) =>
      _channel.invokeMethod<void>('setVirtualizerStrength', <String, dynamic>{
        'strength': strength,
      });

  Future<void> resetToFlat() => _channel.invokeMethod<void>('resetToFlat');

  Future<void> applyBandLevelsAndEffects({
    required List<int> bandLevelsMillibels,
    required int bassBoostStrength,
    required int virtualizerStrength,
  }) =>
      _channel.invokeMethod<void>('applyBandLevelsAndEffects', <String, dynamic>{
        'bandLevels': bandLevelsMillibels,
        'bassBoostStrength': bassBoostStrength,
        'virtualizerStrength': virtualizerStrength,
      });
}
