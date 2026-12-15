import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// Signs students in and out. Google is the only sign-in method.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class AuthRepository {
  /// Returns the signed-in user if a session survives from a previous launch,
  /// otherwise null.
  Future<UserProfile?> restoreSession();

  /// Lets the student pick their school Google account and signs them in,
  /// creating their profile the first time.
  ///
  /// Throws `CancelledFailure` if they close the account chooser, and
  /// `ValidationFailure` if the account is not from a supported university.
  Future<UserProfile> signInWithGoogle();

  Future<void> signOut();
}
