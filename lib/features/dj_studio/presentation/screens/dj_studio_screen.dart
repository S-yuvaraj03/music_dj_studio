import 'package:flutter/material.dart';

/// DJ Studio tab placeholder. Real dual-deck engine arrives Day 10-12.
/// Note: this screen will enforce landscape-only orientation once the
/// real DJ workspace is built - not yet locked today since it's still a
/// placeholder within the shared bottom-nav shell.
class DjStudioScreen extends StatelessWidget {
  const DjStudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('DJ Studio')));
  }
}
