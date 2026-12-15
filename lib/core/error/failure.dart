import 'package:equatable/equatable.dart';

/// An expected error from the data layer, carrying a message that is safe to
/// show to the user.
///
/// Repositories throw only [Failure] subtypes. Anything else that escapes is a
/// programming error and is mapped to [UnexpectedFailure] by [asFailure].
sealed class Failure extends Equatable implements Exception {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [runtimeType, message];

  @override
  String toString() => '$runtimeType: $message';
}

/// The device is offline or the server could not be reached.
final class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message =
        "You're offline or the server can't be reached. "
        'Check your connection and try again.',
  ]);
}

/// The request was understood but the input was rejected.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {this.code});

  /// The server's machine-readable reason, such as `country_conflict` or
  /// `username_cooldown`, so the app never has to read [message].
  final String? code;

  @override
  List<Object?> get props => [...super.props, code];
}

/// The requested item does not exist (or no longer exists).
final class NotFoundFailure extends Failure {
  const NotFoundFailure([
    super.message = "We couldn't find what you were looking for.",
  ]);
}

/// There is no signed-in user, or the session has expired.
final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure([
    super.message = 'Your session has ended. Please sign in again.',
  ]);
}

/// The user backed out of something they started, such as closing the
/// account chooser. Not an error worth showing.
final class CancelledFailure extends Failure {
  const CancelledFailure([super.message = 'Cancelled.']);
}

/// Anything the app did not anticipate.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure([
    super.message = 'Something went wrong. Please try again.',
  ]);
}

/// Normalises any thrown object into a [Failure].
Failure asFailure(Object error) {
  return error is Failure ? error : const UnexpectedFailure();
}
