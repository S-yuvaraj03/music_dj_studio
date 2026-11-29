import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/routing/app_route.dart';
import '../../../../core/routing/app_router_x.dart';

/// The DJ Studio tab: a launcher. The workspace itself is a full-screen,
/// landscape-only route of its own (see DjWorkspaceScreen) - a tab inside
/// the bottom-nav shell can neither lock the orientation cleanly nor give
/// two decks the screen height they need.
class DjStudioScreen extends StatelessWidget {
  const DjStudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('DJ Studio')),
      body: Center(
        child: Padding(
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
                'crossfader, speed control and seeking.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.spacingLg),
              FilledButton.icon(
                onPressed: () => context.pushRoute(AppRoute.djWorkspace),
                icon: const Icon(Icons.open_in_full),
                label: const Text('Open DJ Studio'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
