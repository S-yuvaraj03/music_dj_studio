import 'package:music_dj_studio/core/error/failures.dart';

/// A lightweight Either-style result type.
///
/// Every Repository and UseCase in this project returns a [Result] instead
/// of throwing exceptions for *expected* failure states (no internet, file
/// not found, permission denied, etc). This keeps calling code (BLoCs,
/// widgets) free of try-catch chains and nested if-else failure handling.
///
/// Usage:
/// ```dart
/// final result = await repository.getTrackById(id);
/// switch (result) {
///   case Success(:final data) => emit(PlayerLoaded(data)),
///   case Error(:final failure) => emit(PlayerFailed(failure)),
/// }
/// ```
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;
  bool get isError => this is Error<T>;

  /// Returns the success value, or null if this is an [Error].
  T? get valueOrNull => switch (this) {
        Success<T>(:final data) => data,
        Error<T>() => null,
      };
}

final class Success<T> extends Result<T> {
  const Success(this.data);

  final T data;
}

final class Error<T> extends Result<T> {
  const Error(this.failure);

  final Failure failure;
}
