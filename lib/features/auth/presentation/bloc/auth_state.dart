import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => <Object?>[];
}

final class AuthInitial extends AuthState {
  const AuthInitial();
}

final class AuthLoading extends AuthState {
  const AuthLoading();
}

final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.profile);

  final UserProfile profile;

  @override
  List<Object?> get props => <Object?>[profile];
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

final class AuthFailureState extends AuthState {
  const AuthFailureState(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => <Object?>[failure];
}
