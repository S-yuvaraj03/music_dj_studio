/// Base failure type for all expected error states across the app.
///
/// Sealed so every `switch` on a [Failure] is exhaustive and compiler-checked
/// - no `if (failure is X) ... else if (failure is Y)` chains anywhere in
/// the codebase.
sealed class Failure {
  const Failure(this.message);

  final String message;
}

final class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'No internet connection.']);
}

final class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Local data could not be read.']);
}

final class PermissionFailure extends Failure {
  const PermissionFailure([super.message = 'Required permission was denied.']);
}

final class FileNotFoundFailure extends Failure {
  const FileNotFoundFailure([super.message = 'File could not be located.']);
}

final class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Authentication failed.']);
}

final class NativeChannelFailure extends Failure {
  const NativeChannelFailure([
    super.message = 'Native platform operation failed.',
  ]);
}

final class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'Something went wrong.']);
}
