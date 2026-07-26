import 'package:flutter/material.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/widgets/track_list_tile.dart';
import 'package:music_dj_studio/features/library/domain/entities/album.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_tracks_for_album_usecase.dart';
import 'package:music_dj_studio/features/player/presentation/player_context_x.dart';

/// Shows every track in an album - this is the screen that was
/// completely missing before Day 8 (tapping an album previously only
/// supported rename via long-press, never "open").
class AlbumDetailScreen extends StatelessWidget {
  const AlbumDetailScreen({required this.album, super.key});

  final Album album;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(album.displayName)),
      body: FutureBuilder<Result<List<Track>>>(
        future: getIt<GetTracksForAlbumUseCase>()(
          GetTracksForAlbumParams(album.albumId),
        ),
        builder: (
          BuildContext context,
          AsyncSnapshot<Result<List<Track>>> snapshot,
        ) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final List<Track> tracks = snapshot.data!.valueOrNull ?? <Track>[];
          if (tracks.isEmpty) {
            return const Center(
              child: Text('No tracks found for this album.'),
            );
          }

          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(AppConstants.spacingMd),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${album.artistName} • ${tracks.length} tracks',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => context.playTrackList(tracks, 0),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Play All'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: tracks.length,
                  itemBuilder: (BuildContext context, int index) {
                    return TrackListTile(
                      track: tracks[index],
                      onTap: () => context.playTrackList(tracks, index),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
