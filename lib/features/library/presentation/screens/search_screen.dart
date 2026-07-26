import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/widgets/track_list_tile.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_state.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';
import 'package:music_dj_studio/features/player/presentation/player_context_x.dart';

/// Reused for two distinct contexts, rather than building a second
/// search UI:
/// - Default (`addToQueueMode: false`): tapping a result plays it now
///   (Library/Home/normal search entry points).
/// - `addToQueueMode: true` (used by the Queue screen): tapping a
///   result appends it to the live queue instead of interrupting
///   playback, then returns to the Queue screen.
class SearchScreen extends StatelessWidget {
  const SearchScreen({this.addToQueueMode = false, super.key});

  final bool addToQueueMode;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SearchBloc>(
      create: (_) => getIt<SearchBloc>()..add(const SearchRecentRequested()),
      child: _SearchView(addToQueueMode: addToQueueMode),
    );
  }
}

class _SearchView extends StatefulWidget {
  const _SearchView({required this.addToQueueMode});

  final bool addToQueueMode;

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: widget.addToQueueMode
                ? 'Search a song to add to queue'
                : 'Search title, artist, or album',
            border: InputBorder.none,
          ),
          onChanged: (String value) =>
              context.read<SearchBloc>().add(SearchQueryChanged(value)),
          onSubmitted: (String value) =>
              context.read<SearchBloc>().add(SearchSubmitted(value)),
        ),
      ),
      body: BlocBuilder<SearchBloc, SearchState>(
        builder: (BuildContext context, SearchState state) {
          if (state.showRecentSearches) {
            return _RecentSearchesView(
              recentSearches: state.recentSearches,
              onTap: (String query) {
                _controller.text = query;
                context.read<SearchBloc>().add(SearchSubmitted(query));
              },
            );
          }

          if (state.isSearching) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.results.isEmpty) {
            return const Center(child: Text('No matches found.'));
          }

          return ListView.builder(
            itemCount: state.results.length,
            itemBuilder: (BuildContext context, int index) {
              final Track track = state.results[index];
              return TrackListTile(
                track: track,
                trailing: widget.addToQueueMode
                    ? const Icon(Icons.playlist_add)
                    : null,
                onTap: widget.addToQueueMode
                    ? () {
                        context
                            .read<PlayerBloc>()
                            .add(PlayerTrackAddedToQueue(track));
                        Navigator.of(context).pop();
                      }
                    : () => context.playTrackList(state.results, index),
              );
            },
          );
        },
      ),
    );
  }
}

class _RecentSearchesView extends StatelessWidget {
  const _RecentSearchesView({
    required this.recentSearches,
    required this.onTap,
  });

  final List<String> recentSearches;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    if (recentSearches.isEmpty) {
      return const Center(
        child: Text('Start typing to search your library.'),
      );
    }

    return ListView(
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.all(AppConstants.spacingMd),
          child: Text('Recent searches'),
        ),
        ...recentSearches.map(
          (String query) => ListTile(
            leading: const Icon(Icons.history),
            title: Text(query),
            onTap: () => onTap(query),
          ),
        ),
      ],
    );
  }
}
