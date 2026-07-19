import 'package:flutter/material.dart';

/// Home tab placeholder. Real content (greeting, Recently Played carousel,
/// Continue Listening, Trending playlists) arrives with the Library and
/// Playlists features (Days 4-6).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Home')));
  }
}
