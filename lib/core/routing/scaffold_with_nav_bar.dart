import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/player/presentation/widgets/mini_player.dart';

/// Bottom navigation scaffold for the four main tabs: Home, Library,
/// DJ Studio, Settings.
///
/// This widget only renders the [navigationShell] passed to it by
/// go_router's `StatefulShellRoute.indexedStack` and reports tap events
/// back via `navigationShell.goBranch` - it holds no business logic,
/// per our "zero business logic in UI screens" rule.
class ScaffoldWithNavBar extends StatelessWidget {
  const ScaffoldWithNavBar({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Day 7 addition: persistent mini-player, hidden automatically
          // (renders as SizedBox.shrink) when nothing is queued.
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onDestinationSelected,
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.graphic_eq_outlined),
                selectedIcon: Icon(Icons.graphic_eq),
                label: 'DJ Studio',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onDestinationSelected(int index) {
    // `initialLocation: true` keeps re-tapping the active tab from pushing
    // a duplicate route - it pops back to that branch's root instead.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }
}
