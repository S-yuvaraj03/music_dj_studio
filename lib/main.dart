import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/routing/app_router.dart';
import 'package:music_dj_studio/core/routing/auth_status_notifier.dart';
import 'package:music_dj_studio/core/theme/app_theme.dart';
import 'package:music_dj_studio/core/theme/app_theme_mode.dart';
import 'package:music_dj_studio/features/auth/data/models/user_profile_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/album_override_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/favorite_track_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/playback_stats_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/track_hive_model.dart';
import 'package:music_dj_studio/features/player/data/models/bookmark_hive_model.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_bloc.dart';
import 'package:music_dj_studio/features/player/presentation/bloc/player_event.dart';
import 'package:music_dj_studio/features/playlists/data/models/playlist_hive_model.dart';
import 'package:music_dj_studio/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await Hive.initFlutter();
  Hive.registerAdapter(UserProfileHiveAdapter());
  Hive.registerAdapter(TrackHiveAdapter());
  Hive.registerAdapter(AlbumOverrideHiveAdapter());
  Hive.registerAdapter(PlaylistHiveAdapter());
  Hive.registerAdapter(FavoriteTrackHiveAdapter());
  Hive.registerAdapter(PlaybackStatsHiveAdapter());
  Hive.registerAdapter(BookmarkHiveAdapter());

  await configureDependencies();

  runApp(const MusicDjStudioApp());
}

/// Root widget. [AuthStatusNotifier] comes from the DI container - the
/// same instance [AuthBloc] updates on login/logout, so go_router's
/// redirect guard reacts automatically. Day 7 adds a single, app-wide
/// [PlayerBloc] provider (singleton from DI, not per-screen) so playback
/// state survives navigation - the mini-player and full player screen
/// both read the same instance.
class MusicDjStudioApp extends StatefulWidget {
  const MusicDjStudioApp({super.key});

  @override
  State<MusicDjStudioApp> createState() => _MusicDjStudioAppState();
}

class _MusicDjStudioAppState extends State<MusicDjStudioApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = buildAppRouter(getIt<AuthStatusNotifier>());
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PlayerBloc>(
      create: (_) =>
          getIt<PlayerBloc>()..add(const PlayerStreamsSubscribed()),
      child: MaterialApp.router(
        title: 'Music DJ Studio',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.themeFor(AppThemeMode.light),
        darkTheme: AppTheme.themeFor(AppThemeMode.dark),
        routerConfig: _router,
      ),
    );
  }
}
