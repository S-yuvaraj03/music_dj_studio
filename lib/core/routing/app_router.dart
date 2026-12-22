import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'app_route.dart';
import 'auth_status_notifier.dart';
import 'scaffold_with_nav_bar.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/dj_studio/presentation/screens/dj_studio_screen.dart';
import '../../features/dj_studio/presentation/screens/dj_workspace_screen.dart';
import '../../features/mix_creator/presentation/screens/mix_creator_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/library/domain/entities/album.dart';
import '../../features/library/domain/entities/artist.dart';
import '../../features/library/presentation/screens/album_detail_screen.dart';
import '../../features/library/presentation/screens/artist_detail_screen.dart';
import '../../features/library/presentation/screens/library_screen.dart';
import '../../features/library/presentation/screens/search_screen.dart';
import '../../features/equalizer/presentation/screens/equalizer_screen.dart';
import '../../features/player/presentation/screens/player_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';

/// Builds the app's [GoRouter] instance.
///
/// [authStatusNotifier] drives automatic redirect re-evaluation on
/// sign-in/sign-out (see [AuthStatusNotifier]) - Day 3 wires the real
/// Auth BLoC to call `updateAuthStatus(...)` on this same instance;
/// nothing here needs to change when that happens.
GoRouter buildAppRouter(AuthStatusNotifier authStatusNotifier) {
  return GoRouter(
    initialLocation: AppRoute.splash.path,
    refreshListenable: authStatusNotifier,
    redirect: (BuildContext context, GoRouterState state) {
      final bool isAuthenticated = authStatusNotifier.isAuthenticated;
      final bool isOnSplash = state.matchedLocation == AppRoute.splash.path;
      final bool isOnLogin = state.matchedLocation == AppRoute.login.path;

      // Splash decides its own next step (Day 3 logic) - never redirected
      // away from automatically.
      if (isOnSplash) return null;

      if (!isAuthenticated && !isOnLogin) return AppRoute.login.path;
      if (isAuthenticated && isOnLogin) return AppRoute.home.path;

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoute.splash.path,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        path: AppRoute.login.path,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      GoRoute(
        path: AppRoute.search.path,
        builder: (BuildContext context, GoRouterState state) =>
            const SearchScreen(),
      ),
      GoRoute(
        path: AppRoute.albumDetail.path,
        // Album is passed via `extra` (context.pushRoute(..., extra: album))
        // rather than a URL param - keeps the enum-based path pattern
        // intact while still carrying a full domain object, consistent
        // with how AppRouterContextX already supports `extra`.
        builder: (BuildContext context, GoRouterState state) =>
            AlbumDetailScreen(album: state.extra! as Album),
      ),
      GoRoute(
        path: AppRoute.artistDetail.path,
        builder: (BuildContext context, GoRouterState state) =>
            ArtistDetailScreen(artist: state.extra! as Artist),
      ),
      GoRoute(
        path: AppRoute.player.path,
        builder: (BuildContext context, GoRouterState state) =>
            const PlayerScreen(),
      ),
      GoRoute(
        path: AppRoute.equalizer.path,
        builder: (BuildContext context, GoRouterState state) =>
            const EqualizerScreen(),
      ),
      GoRoute(
        path: AppRoute.djWorkspace.path,
        builder: (BuildContext context, GoRouterState state) =>
            const DjWorkspaceScreen(),
      ),
      GoRoute(
        path: AppRoute.mixCreator.path,
        builder: (BuildContext context, GoRouterState state) =>
            const MixCreatorScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (
          BuildContext context,
          GoRouterState state,
          StatefulNavigationShell navigationShell,
        ) =>
            ScaffoldWithNavBar(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoute.home.path,
                builder: (BuildContext context, GoRouterState state) =>
                    const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoute.library.path,
                builder: (BuildContext context, GoRouterState state) =>
                    const LibraryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoute.djStudio.path,
                builder: (BuildContext context, GoRouterState state) =>
                    const DjStudioScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoute.settings.path,
                builder: (BuildContext context, GoRouterState state) =>
                    const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
