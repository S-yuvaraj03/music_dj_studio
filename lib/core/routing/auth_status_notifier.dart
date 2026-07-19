import 'package:flutter/foundation.dart';

/// Tracks whether a user is signed in, for use as go_router's
/// `refreshListenable` (so route redirects re-evaluate automatically when
/// auth state changes - no manual navigation calls needed on login/logout).
///
/// Today this is a placeholder always reporting "not authenticated" so the
/// redirect *mechanism* can be built and tested now. On Day 3, the real Auth
/// BLoC/Repository will update [isAuthenticated] based on the cached Hive
/// profile / Firebase SSO session - this class's public shape does not
/// change, only its internal wiring, so no other routing file needs
/// modification when that happens.
class AuthStatusNotifier extends ChangeNotifier {
  bool _isAuthenticated = false;

  bool get isAuthenticated => _isAuthenticated;

  void updateAuthStatus({required bool isAuthenticated}) {
    if (_isAuthenticated == isAuthenticated) return;
    _isAuthenticated = isAuthenticated;
    notifyListeners();
  }
}
