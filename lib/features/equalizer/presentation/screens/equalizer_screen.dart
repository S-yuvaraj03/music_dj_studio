import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../domain/entities/custom_equalizer_preset.dart';
import '../bloc/equalizer_bloc.dart';
import '../bloc/equalizer_event.dart';
import '../bloc/equalizer_state.dart';

class EqualizerScreen extends StatelessWidget {
  const EqualizerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<EqualizerBloc>(
      create: (_) => getIt<EqualizerBloc>()..add(const EqualizerInitializeRequested()),
      child: const _EqualizerView(),
    );
  }
}

class _EqualizerView extends StatelessWidget {
  const _EqualizerView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Equalizer'),
        actions: <Widget>[
          BlocBuilder<EqualizerBloc, EqualizerState>(
            builder: (BuildContext context, EqualizerState state) {
              if (!state.capabilities.isSupported) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Reset to flat',
                onPressed: () => context.read<EqualizerBloc>().add(const EqualizerResetRequested()),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<EqualizerBloc, EqualizerState>(
        builder: (BuildContext context, EqualizerState state) {
          if (state.isLoading) return const Center(child: CircularProgressIndicator());
          if (!state.capabilities.isSupported) return const _UnsupportedView();

          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.spacingMd),
              child: Column(
                children: <Widget>[
                  if (state.capabilities.nativePresetNames.isNotEmpty) _PresetSelector(state: state),
                  const SizedBox(height: AppConstants.spacingLg),
                  _BandSliders(state: state),
                  const SizedBox(height: AppConstants.spacingLg),
                  if (state.capabilities.bassBoostSupported)
                    _StrengthSlider(
                      label: 'Bass Boost',
                      value: state.bassBoostStrength,
                      onChanged: (int v) => context.read<EqualizerBloc>().add(EqualizerBassBoostChanged(v)),
                    ),
                  if (state.capabilities.virtualizerSupported)
                    _StrengthSlider(
                      label: 'Stereo Width',
                      value: state.virtualizerStrength,
                      onChanged: (int v) => context.read<EqualizerBloc>().add(EqualizerVirtualizerChanged(v)),
                    ),
                  const SizedBox(height: AppConstants.spacingLg),
                  _CustomPresetsSection(state: state),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _UnsupportedView extends StatelessWidget {
  const _UnsupportedView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(AppConstants.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.equalizer, size: 48),
            SizedBox(height: AppConstants.spacingMd),
            Text(
              "Equalizer isn't available on this device, or no track "
              'is currently loaded. Start playing a song, then check '
              'back here.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetSelector extends StatelessWidget {
  const _PresetSelector({required this.state});
  final EqualizerState state;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppConstants.spacingSm,
      children: List<Widget>.generate(
        state.capabilities.nativePresetNames.length,
        (int index) => ChoiceChip(
          label: Text(state.capabilities.nativePresetNames[index]),
          selected: false,
          onSelected: (_) => context.read<EqualizerBloc>().add(EqualizerNativePresetSelected(index)),
        ),
      ),
    );
  }
}

class _BandSliders extends StatelessWidget {
  const _BandSliders({required this.state});
  final EqualizerState state;

  @override
  Widget build(BuildContext context) {
    final int minLevel = state.capabilities.minLevelMillibels;
    final int maxLevel = state.capabilities.maxLevelMillibels;

    return SizedBox(
      height: 220,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List<Widget>.generate(state.capabilities.numberOfBands, (int band) {
          final int level = band < state.bandLevelsMillibels.length ? state.bandLevelsMillibels[band] : 0;
          final int freqHz = band < state.capabilities.centerFrequenciesHz.length
              ? state.capabilities.centerFrequenciesHz[band]
              : 0;

          return Column(
            children: <Widget>[
              Expanded(
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Slider(
                    value: level.toDouble().clamp(minLevel.toDouble(), maxLevel.toDouble()),
                    min: minLevel.toDouble(),
                    max: maxLevel.toDouble(),
                    onChanged: (double v) => context.read<EqualizerBloc>().add(
                          EqualizerBandLevelChanged(bandIndex: band, levelMillibels: v.toInt()),
                        ),
                  ),
                ),
              ),
              Text(
                freqHz >= 1000 ? '${freqHz ~/ 1000}k' : '$freqHz',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _StrengthSlider extends StatelessWidget {
  const _StrengthSlider({required this.label, required this.value, required this.onChanged});
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        Slider(value: value.toDouble(), max: 1000, onChanged: (double v) => onChanged(v.toInt())),
      ],
    );
  }
}

class _CustomPresetsSection extends StatelessWidget {
  const _CustomPresetsSection({required this.state});
  final EqualizerState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Your Presets', style: Theme.of(context).textTheme.titleSmall),
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Save current'),
              onPressed: () => _showSaveDialog(context),
            ),
          ],
        ),
        if (state.customPresets.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppConstants.spacingSm),
            child: Text('No saved presets yet.'),
          )
        else
          ...state.customPresets.map(
            (CustomEqualizerPreset preset) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(preset.name),
              onTap: () => context.read<EqualizerBloc>().add(EqualizerCustomPresetApplied(preset.id)),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => context.read<EqualizerBloc>().add(EqualizerCustomPresetDeleted(preset.id)),
              ),
            ),
          ),
      ],
    );
  }

  void _showSaveDialog(BuildContext context) {
    final TextEditingController controller = TextEditingController();
    final EqualizerBloc bloc = context.read<EqualizerBloc>();

    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Save preset'),
          content: TextField(controller: controller, autofocus: true),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                bloc.add(EqualizerCustomPresetSaved(controller.text.trim()));
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }
}
