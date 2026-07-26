import 'package:flutter/material.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/widgets/track_list_tile.dart';
import 'package:music_dj_studio/features/library/domain/entities/artist.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_tracks_for_artist_usecase.dart';
import 'package:music_dj_studio/features/player/presentation/player_context_x.dart';

/// Mirrors AlbumDetailScreen's structure intentionally (same list
/// layout, same "Play All" affordance, same TrackListTile) - the two
/// screens differ only in which use case fetches their tracks and the
/// header text, per the request to keep Artist's UI consistent with
/// Album's.
class ArtistDetailScreen extends StatelessWidget {
  const ArtistDetailScreen({required this.artist, super.key});

  final Artist artist;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(artist.name)),
      body: FutureBuilder<Result<List<Track>>>(
        future: getIt<GetTracksForArtistUseCase>()(
          GetTracksForArtistParams(artist.name),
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
              child: Text('No tracks found for this artist.'),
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
                        '${artist.albumCount} albums • ${tracks.length} tracks',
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
