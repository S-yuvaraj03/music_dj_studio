import 'package:equatable/equatable.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Dispatched once by Splash on app launch to check for a cached profile
/// with zero network calls.
final class AuthCheckCachedProfileRequested extends AuthEvent {
  const AuthCheckCachedProfileRequested();
}

final class AuthGoogleSignInRequested extends AuthEvent {
  const AuthGoogleSignInRequested();
}

final class AuthAppleSignInRequested extends AuthEvent {
  const AuthAppleSignInRequested();
}

final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

final class AuthSwitchProfileRequested extends AuthEvent {
  const AuthSwitchProfileRequested(this.userId);

  final String userId;

  @override
  List<Object?> get props => <Object?>[userId];
}
