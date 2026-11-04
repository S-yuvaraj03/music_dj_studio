import 'package:flutter/material.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/widgets/track_list_tile.dart';
import '../../../library/domain/entities/track.dart';
import '../../../library/domain/usecases/get_all_tracks_usecase.dart';
import '../../data/datasources/dj_engine_test_datasource.dart';
import '../../domain/entities/crossfader_curve.dart';

/// Phase 10c: real dual-deck playback - Deck A and Deck B each pick and
/// play their own song independently, mixed together live in the
/// native engine. No crossfader yet (Phase 10d) - each deck has its own
/// manual volume slider for now, proving gain control works before the
/// crossfader links the two together.
class DjStudioScreen extends StatefulWidget {
  const DjStudioScreen({super.key});

  @override
  State<DjStudioScreen> createState() => _DjStudioScreenState();
}

class _DjStudioScreenState extends State<DjStudioScreen> {
  final DjEngineTestDataSource _engine = const DjEngineTestDataSource();

  @override
  void dispose() {
    _engine.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DJ Studio')),
      body: const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            Text(
              'Phase 10d: dual-deck + crossfader',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            Expanded(
              child: Row(
                children: <Widget>[
                  Expanded(child: _DeckPanel(deckIndex: 0, label: 'Deck A')),
                  SizedBox(width: 16),
                  Expanded(child: _DeckPanel(deckIndex: 1, label: 'Deck B')),
                ],
              ),
            ),
            SizedBox(height: 16),
            _CrossfaderPanel(),
          ],
        ),
      ),
    );
  }
}

class _DeckPanel extends StatefulWidget {
  const _DeckPanel({required this.deckIndex, required this.label});

  final int deckIndex;
  final String label;

  @override
  State<_DeckPanel> createState() => _DeckPanelState();
}

class _DeckPanelState extends State<_DeckPanel> {
  final DjEngineTestDataSource _engine = const DjEngineTestDataSource();
  bool _isLoading = false;
  bool _isPlaying = false;
  String? _loadedTrackTitle;
  String? _errorMessage;
  double _gain = 1.0;

  Future<void> _pickAndLoadTrack() async {
    final Result<List<Track>> result = await getIt<GetAllTracksUseCase>()(
      const NoParams(),
    );
    final List<Track> tracks = result.valueOrNull ?? <Track>[];

    if (!mounted) return;
    if (tracks.isEmpty) {
      setState(
        () => _errorMessage = 'No songs found - scan your library first.',
      );
      return;
    }

    final Track? picked = await showModalBottomSheet<Track>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: tracks.length,
            itemBuilder: (BuildContext context, int index) {
              return TrackListTile(
                track: tracks[index],
                onTap: () => Navigator.of(sheetContext).pop(tracks[index]),
              );
            },
          ),
        );
      },
    );

    if (picked == null) return;
    await _loadTrack(picked);
  }

  Future<void> _loadTrack(Track track) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final bool success = await _engine.loadTrack(
        widget.deckIndex,
        track.filePath,
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isPlaying = success;
        _loadedTrackTitle = success ? track.title : null;
        if (!success) {
          _errorMessage =
              'Could not load this track - check logcat "DjAudioEngine".';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Method channel error: $e';
      });
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await _engine.pause(widget.deckIndex);
    } else {
      await _engine.play(widget.deckIndex);
    }
    setState(() => _isPlaying = !_isPlaying);
  }

  Future<void> _onGainChanged(double value) async {
    setState(() => _gain = value);
    await _engine.setGain(widget.deckIndex, value);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(widget.label, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (_loadedTrackTitle != null)
              Text(
                _loadedTrackTitle!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 12),
            if (_isLoading)
              const CircularProgressIndicator()
            else
              Column(
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: _pickAndLoadTrack,
                    icon: const Icon(Icons.library_music),
                    label: const Text('Pick Song'),
                  ),
                  if (_loadedTrackTitle != null) ...<Widget>[
                    const SizedBox(height: 8),
                    IconButton.filledTonal(
                      onPressed: _togglePlayPause,
                      icon: Icon(
                        _isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        const Icon(Icons.volume_down, size: 18),
                        Expanded(
                          child: Slider(
                            value: _gain,
                            onChanged: _onGainChanged,
                          ),
                        ),
                        const Icon(Icons.volume_up, size: 18),
                      ],
                    ),
                  ],
                ],
              ),
            if (_errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CrossfaderPanel extends StatefulWidget {
  const _CrossfaderPanel();

  @override
  State<_CrossfaderPanel> createState() => _CrossfaderPanelState();
}

class _CrossfaderPanelState extends State<_CrossfaderPanel> {
  final DjEngineTestDataSource _engine = const DjEngineTestDataSource();
  double _position = 0.5;
  CrossfaderCurve _curve = CrossfaderCurve.linear;

  @override
  void initState() {
    super.initState();
    // Sync the native engine with what the slider shows from the first
    // frame - otherwise the UI says "centered" while native is still at
    // its default of both decks wide open.
    _apply();
  }

  Future<void> _apply() async {
    try {
      await _engine.setCrossfader(_position, _curve);
    } catch (_) {
      // The DJ engine is Android-only for now; on other platforms the
      // channel has no handler. Deck panels surface their own errors.
    }
  }

  Future<void> _onPositionChanged(double value) async {
    setState(() => _position = value);
    await _apply();
  }

  Future<void> _onCurveChanged(CrossfaderCurve curve) async {
    setState(() => _curve = curve);
    await _apply();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Text('A', style: TextStyle(fontWeight: FontWeight.bold)),
                Expanded(
                  child: Slider(
                    value: _position,
                    onChanged: _onPositionChanged,
                  ),
                ),
                const Text('B', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            SegmentedButton<CrossfaderCurve>(
              showSelectedIcon: false,
              segments: CrossfaderCurve.values
                  .map(
                    (CrossfaderCurve c) => ButtonSegment<CrossfaderCurve>(
                      value: c,
                      label: Text(_curveLabel(c)),
                    ),
                  )
                  .toList(),
              selected: <CrossfaderCurve>{_curve},
              onSelectionChanged: (Set<CrossfaderCurve> selection) =>
                  _onCurveChanged(selection.first),
            ),
          ],
        ),
      ),
    );
  }
}

String _curveLabel(CrossfaderCurve curve) => switch (curve) {
      CrossfaderCurve.linear => 'Linear',
      CrossfaderCurve.equalPower => 'Equal power',
      CrossfaderCurve.fullCenter => 'DJ full',
    };
