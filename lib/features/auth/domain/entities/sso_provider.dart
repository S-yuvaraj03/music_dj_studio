/// The SSO providers this app supports. Email/password is intentionally
/// not a member here - the project's confirmed decision is SSO-only
/// authentication (Google + Apple), no fallback.
enum SsoProvider {
  google,
  apple;

  String get label => switch (this) {
        SsoProvider.google => 'Google',
        SsoProvider.apple => 'Apple',
      };
}
