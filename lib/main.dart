import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/routing/app_router.dart';
import 'package:music_dj_studio/core/routing/auth_status_notifier.dart';
import 'package:music_dj_studio/core/theme/app_theme.dart';
import 'package:music_dj_studio/core/theme/app_theme_mode.dart';
import 'package:music_dj_studio/features/auth/data/models/user_profile_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/album_override_hive_model.dart';
import 'package:music_dj_studio/features/library/data/models/track_hive_model.dart';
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

  await configureDependencies();

  runApp(const MusicDjStudioApp());
}

/// Root widget. [AuthStatusNotifier] comes from the DI container
/// (registered as a singleton) - the same instance [AuthBloc] updates on
/// login/logout, so go_router's redirect guard reacts automatically with
/// no manual navigation calls anywhere in the app.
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
    return MaterialApp.router(
      title: 'Music DJ Studio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeFor(AppThemeMode.light),
      darkTheme: AppTheme.themeFor(AppThemeMode.dark),
      routerConfig: _router,
    );
  }
}
