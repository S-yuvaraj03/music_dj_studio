import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/routing/app_route.dart';
import 'package:music_dj_studio/core/routing/app_router_x.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_event.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_state.dart';

/// Checks for a cached profile with zero network calls (offline-first
/// login model) and navigates to Home or Login accordingly. This is the
/// real logic Day 1/2's placeholder called for.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>(
      create: (_) => getIt<AuthBloc>()
        ..add(const AuthCheckCachedProfileRequested()),
      child: BlocListener<AuthBloc, AuthState>(
        listener: (BuildContext context, AuthState state) {
          switch (state) {
            case AuthAuthenticated():
              context.goToRoute(AppRoute.home);
            case AuthUnauthenticated():
            case AuthFailureState():
              context.goToRoute(AppRoute.login);
            case AuthInitial():
            case AuthLoading():
              break;
          }
        },
        child: const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
    );
  }
}
