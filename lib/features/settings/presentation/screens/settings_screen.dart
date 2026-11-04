import 'package:flutter/material.dart';
import '../../../../core/routing/app_route.dart';
import '../../../../core/routing/app_router_x.dart';

/// Settings tab - still mostly a placeholder (full content: theme
/// picker, language switch, cache management, backup/restore arrives
/// Day 13), but Day 9 adds the one real entry point it needs today:
/// a way to reach the Equalizer.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.equalizer),
            title: const Text('Equalizer'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.pushRoute(AppRoute.equalizer),
          ),
        ],
      ),
    );
  }
}
