/// Every navigable destination in the app, defined once.
///
/// No widget constructs a route path string directly - navigation always
/// goes through `context.goToRoute(AppRoute.x)` (see `go_router_x.dart`
/// extension), keeping route names compile-time-checked and refactor-safe.
enum AppRoute {
  splash('/splash'),
  login('/login'),
  home('/home'),
  library('/library'),
  search('/library/search'),
  albumDetail('/library/album-detail'),
  artistDetail('/library/artist-detail'),
  player('/player'),
  equalizer('/equalizer'),
  djStudio('/dj-studio'),
  djWorkspace('/dj-workspace'),
  mixCreator('/mix-creator'),
  settings('/settings');

  const AppRoute(this.path);

  /// The path segment registered with go_router for this route.
  final String path;
}
