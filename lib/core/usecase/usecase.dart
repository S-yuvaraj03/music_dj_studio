import 'package:music_dj_studio/core/error/result.dart';

/// Base contract for a single-responsibility Use Case.
///
/// [ReturnType] is the success return type, [Params] is the input the use
/// case needs. Use [NoParams] when a use case takes no arguments.
///
/// Renamed from the original `Type` to [ReturnType] - `Type` is a built-in
/// Dart class (`dart:core`'s `Type`), so using it as a generic parameter
/// name shadows that built-in and can cause confusing errors if a use case
/// ever needs to reference the real `Type` class. [ReturnType] is the
/// standing convention from here on for every use case in every feature.
///
/// Every use case in every feature module implements this - BLoCs call
/// use cases, never Repositories directly, keeping business logic out of
/// the presentation layer entirely.
abstract interface class UseCase<ReturnType, Params> {
  Future<Result<ReturnType>> call(Params params);
}

/// Marker type for use cases that require no parameters.
final class NoParams {
  const NoParams();
}
