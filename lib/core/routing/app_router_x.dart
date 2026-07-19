import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:music_dj_studio/core/routing/app_route.dart';

/// Type-safe navigation helpers.
///
/// Screens call `context.goToRoute(AppRoute.library)` instead of
/// `context.go('/library')` - the enum is the single source of truth for
/// path strings, so renaming a route path never requires hunting through
/// widget code.
extension AppRouterContextX on BuildContext {
  void goToRoute(AppRoute route, {Object? extra}) =>
      go(route.path, extra: extra);

  void pushRoute(AppRoute route, {Object? extra}) =>
      push(route.path, extra: extra);
}
