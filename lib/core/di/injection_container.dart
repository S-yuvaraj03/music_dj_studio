import 'package:get_it/get_it.dart';
import 'package:music_dj_studio/core/routing/auth_status_notifier.dart';
import 'package:music_dj_studio/features/auth/di/auth_injection.dart';
import 'package:music_dj_studio/features/library/di/library_injection.dart';
import 'package:music_dj_studio/features/player/di/player_injection.dart';
import 'package:music_dj_studio/features/playlists/di/playlists_injection.dart';

/// Global service locator instance.
///
/// Registration is manual and explicit (no code-gen / annotations) after
/// `injectable` was removed due to an unresolvable analyzer version
/// conflict with `isar_generator` (isar_generator requires
/// `analyzer <6.0.0`; injectable_generator requires `analyzer ^6.4.1`+ -
/// the two cannot coexist in one pubspec).
///
/// Each feature module exposes its own `registerXDependencies(GetIt getIt)`
/// function, and this file calls each one in [configureDependencies].
final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  // Core singleton: shared between main.dart's router setup and AuthBloc,
  // so login/logout automatically drives go_router's redirect guard with
  // no manual navigation calls anywhere.
  getIt.registerLazySingleton<AuthStatusNotifier>(AuthStatusNotifier.new);

  registerAuthDependencies(getIt);
  registerLibraryDependencies(getIt);
  registerPlaylistsDependencies(getIt);
  registerPlayerDependencies(getIt);

  // Future feature modules add one line each here, e.g.:
  //   registerEqualizerDependencies(getIt);
}
