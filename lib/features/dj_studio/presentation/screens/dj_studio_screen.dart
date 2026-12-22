import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/routing/app_route.dart';
import '../../../../core/routing/app_router_x.dart';

/// The DJ Studio tab: a launcher. The workspace itself is a full-screen,
/// landscape-only route of its own (see DjWorkspaceScreen) - a tab inside
/// the bottom-nav shell can neither lock the orientation cleanly nor give
/// two decks the screen height they need. The Mix Creator is the other
/// way in: it makes a finished mix of several songs for you.
class DjStudioScreen extends StatelessWidget {
  const DjStudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('DJ Studio')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.album, size: 72),
              const SizedBox(height: AppConstants.spacingMd),
              Text('Mix two songs live', style: text.titleLarge),
              const SizedBox(height: AppConstants.spacingSm),
              const Text(
                'A full-screen landscape workspace with two decks, a '
                'crossfader, EQ, effects, cues, loops and level meters.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              FilledButton.icon(
                onPressed: () => context.pushRoute(AppRoute.djWorkspace),
                icon: const Icon(Icons.open_in_full),
                label: const Text('Open DJ Studio'),
              ),
              const SizedBox(height: AppConstants.spacingXl),
              const Icon(Icons.queue_music, size: 48),
              const SizedBox(height: AppConstants.spacingMd),
              Text('Or let the app mix for you', style: text.titleLarge),
              const SizedBox(height: AppConstants.spacingSm),
              const Text(
                'Pick 2 to 5 songs and get one continuous mix, with the '
                'beats matched, saved to your Music folder.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              OutlinedButton.icon(
                onPressed: () => context.pushRoute(AppRoute.mixCreator),
                icon: const Icon(Icons.graphic_eq),
                label: const Text('Open Mix Creator'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
