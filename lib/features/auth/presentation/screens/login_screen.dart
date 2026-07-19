import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/constants/app_constants.dart';
import 'package:music_dj_studio/core/di/injection_container.dart';
import 'package:music_dj_studio/core/routing/app_route.dart';
import 'package:music_dj_studio/core/routing/app_router_x.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_event.dart';
import 'package:music_dj_studio/features/auth/presentation/bloc/auth_state.dart';

/// SSO-only login screen (Google + Apple, no email/password - per the
/// locked project decision). Zero business logic here - every button
/// only dispatches an event; [AuthBloc] does the real work.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>(
      create: (_) => getIt<AuthBloc>(),
      child: BlocConsumer<AuthBloc, AuthState>(
        listener: (BuildContext context, AuthState state) {
          if (state case AuthAuthenticated()) {
            context.goToRoute(AppRoute.home);
          }
          if (state case AuthFailureState(:final failure)) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(failure.message)),
            );
          }
        },
        builder: (BuildContext context, AuthState state) {
          final bool isLoading = state is AuthLoading;

          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spacingLg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Music DJ Studio',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppConstants.spacingXl),
                    FilledButton.icon(
                      onPressed: isLoading
                          ? null
                          : () => context
                              .read<AuthBloc>()
                              .add(const AuthGoogleSignInRequested()),
                      icon: const Icon(Icons.g_mobiledata),
                      label: const Text('Continue with Google'),
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                    OutlinedButton.icon(
                      onPressed: isLoading
                          ? null
                          : () => context
                              .read<AuthBloc>()
                              .add(const AuthAppleSignInRequested()),
                      icon: const Icon(Icons.apple),
                      label: const Text('Continue with Apple'),
                    ),
                    if (isLoading) ...<Widget>[
                      const SizedBox(height: AppConstants.spacingLg),
                      const CircularProgressIndicator(),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
