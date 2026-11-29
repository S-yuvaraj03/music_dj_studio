import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/track_list_tile.dart';
import '../../../library/domain/entities/track.dart';

const double _dialogMaxWidth = 520;
const double _dialogMaxHeightFraction = 0.85;

/// Lets the user pick a song from [tracks] (with a search box) and returns
/// it, or null if they dismiss the dialog.
Future<Track?> showTrackPickerDialog(
  BuildContext context,
  List<Track> tracks,
) {
  return showDialog<Track>(
    context: context,
    builder: (BuildContext dialogContext) =>
        _TrackPickerDialog(tracks: tracks),
  );
}

class _TrackPickerDialog extends StatefulWidget {
  const _TrackPickerDialog({required this.tracks});

  final List<Track> tracks;

  @override
  State<_TrackPickerDialog> createState() => _TrackPickerDialogState();
}

class _TrackPickerDialogState extends State<_TrackPickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final String query = _query.trim().toLowerCase();
    final List<Track> shown = query.isEmpty
        ? widget.tracks
        : widget.tracks
            .where(
              (Track t) =>
                  t.title.toLowerCase().contains(query) ||
                  t.artist.toLowerCase().contains(query),
            )
            .toList();
    final double maxHeight =
        MediaQuery.sizeOf(context).height * _dialogMaxHeightFraction;

    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: _dialogMaxWidth,
          maxHeight: maxHeight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppConstants.spacingMd),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search title or artist',
                ),
                onChanged: (String value) => setState(() => _query = value),
              ),
            ),
            Flexible(
              child: shown.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(AppConstants.spacingLg),
                      child: Text('No matching songs.'),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: shown.length,
                      itemBuilder: (BuildContext context, int index) {
                        return TrackListTile(
                          track: shown[index],
                          onTap: () => Navigator.of(context).pop(shown[index]),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
