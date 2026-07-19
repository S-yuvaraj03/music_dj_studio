import 'package:flutter/material.dart';

/// Settings tab placeholder. Real content (theme picker, language switch,
/// EQ presets, backup/restore) arrives Day 13.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Settings')));
  }
}
