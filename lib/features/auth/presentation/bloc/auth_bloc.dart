import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/routing/auth_status_notifier.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/get_cached_profile_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/sign_in_with_apple_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/sign_in_with_google_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/sign_out_usecase.dart';
import 'package:music_dj_studio/features/auth/domain/usecases/switch_profile_usecase.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_event.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required GetCachedProfileUseCase getCachedProfile,
    required SignInWithGoogleUseCase signInWithGoogle,
    required SignInWithAppleUseCase signInWithApple,
    required SignOutUseCase signOut,
    required SwitchProfileUseCase switchProfile,
    required AuthStatusNotifier authStatusNotifier,
  })  : _getCachedProfile = getCachedProfile,
        _signInWithGoogle = signInWithGoogle,
        _signInWithApple = signInWithApple,
        _signOut = signOut,
        _switchProfile = switchProfile,
        _authStatusNotifier = authStatusNotifier,
        super(const AuthInitial()) {
    on<AuthCheckCachedProfileRequested>(_onCheckCachedProfile);
    on<AuthGoogleSignInRequested>(_onGoogleSignIn);
    on<AuthAppleSignInRequested>(_onAppleSignIn);
    on<AuthSignOutRequested>(_onSignOut);
    on<AuthSwitchProfileRequested>(_onSwitchProfile);
  }

  final GetCachedProfileUseCase _getCachedProfile;
  final SignInWithGoogleUseCase _signInWithGoogle;
  final SignInWithAppleUseCase _signInWithApple;
  final SignOutUseCase _signOut;
  final SwitchProfileUseCase _switchProfile;
  final AuthStatusNotifier _authStatusNotifier;

  Future<void> _onCheckCachedProfile(
    AuthCheckCachedProfileRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final Result<UserProfile> result =
        await _getCachedProfile(const NoParams());
    _emitFromResult(result, emit);
  }

  Future<void> _onGoogleSignIn(
    AuthGoogleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final Result<UserProfile> result =
        await _signInWithGoogle(const NoParams());
    _emitFromResult(result, emit);
  }

  Future<void> _onAppleSignIn(
    AuthAppleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final Result<UserProfile> result =
        await _signInWithApple(const NoParams());
    _emitFromResult(result, emit);
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    await _signOut(const NoParams());
    _authStatusNotifier.updateAuthStatus(isAuthenticated: false);
    emit(const AuthUnauthenticated());
  }

  Future<void> _onSwitchProfile(
    AuthSwitchProfileRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final Result<UserProfile> result = await _switchProfile(
      SwitchProfileParams(event.userId),
    );
    _emitFromResult(result, emit);
  }

  /// Shared success/failure -> state mapping, using a switch expression
  /// on the sealed [Result] type instead of an if/else chain, and keeping
  /// [AuthStatusNotifier] (routing) in sync every time auth state changes.
  void _emitFromResult(Result<UserProfile> result, Emitter<AuthState> emit) {
    switch (result) {
      case Success<UserProfile>(:final data):
        _authStatusNotifier.updateAuthStatus(isAuthenticated: true);
        emit(AuthAuthenticated(data));
      case Error<UserProfile>(:final failure):
        _authStatusNotifier.updateAuthStatus(isAuthenticated: false);
        emit(AuthFailureState(failure));
    }
  }
}
