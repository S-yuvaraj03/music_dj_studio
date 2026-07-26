import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/widgets/track_list_tile.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_bloc.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/search_state.dart';
import 'package:music_dj_studio/features/player/presentation/player_context_x.dart';

class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SearchBloc>(
      create: (_) => getIt<SearchBloc>()..add(const SearchRecentRequested()),
      child: const _SearchView(),
    );
  }
}

class _SearchView extends StatefulWidget {
  const _SearchView();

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
          decoration: const InputDecoration(
            hintText: 'Search title, artist, or album',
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
              // Day 8 fix: this row previously had no onTap at all -
              // that's why tapping a search result didn't play
              // anything. Now uses the shared TrackListTile +
              // playTrackList, queuing the full result list so
              // Next/Previous work naturally from here too.
              return TrackListTile(
                track: track,
                onTap: () => context.playTrackList(state.results, index),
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
