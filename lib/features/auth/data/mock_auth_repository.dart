import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/features/auth/domain/auth_repository.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// Stands in for Google's account chooser. Returns the email of the account
/// the student picked, or null if they closed the chooser.
typedef GoogleAccountPicker = Future<String?> Function();

/// In-memory [AuthRepository].
///
/// A real implementation would open Google's own account chooser. Here
/// [pickAccount] supplies the chosen email instead: the running app passes a
/// small on-screen chooser, and tests pass a function that returns a fixed
/// address. With no picker, sign-in opens the seeded demo account.
///
/// The first sign-in with an address creates the account, with a username
/// taken from the email.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._backend, {GoogleAccountPicker? pickAccount})
    : _pickAccount = pickAccount ?? _pickDemoAccount;

  final MockBackend _backend;
  final GoogleAccountPicker _pickAccount;

  static Future<String?> _pickDemoAccount() async => MockBackend.demoEmail;

  @override
  Future<UserProfile?> restoreSession() async {
    await _backend.simulateCall();
    final userId = _backend.currentUserId;
    return userId == null ? null : _backend.profileFor(userId);
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    final picked = await _pickAccount();
    if (picked == null) {
      throw const CancelledFailure();
    }

    final email = picked.trim().toLowerCase();
    final error = Validators.schoolEmail(email);
    final university = Universities.forEmail(email);
    if (error != null || university == null) {
      throw ValidationFailure(error ?? 'Use your school Google account.');
    }

    await _backend.simulateCall();

    final existing = _backend.users.values
        .where((user) => user.email == email)
        .firstOrNull;
    final (first, last) = nameFromEmail(email);
    final user =
        existing ??
        _backend.createUser(
          email: email,
          university: university,
          firstName: first,
          lastName: last,
        );
    _backend.currentUserId = user.id;
    return _backend.profileFor(user.id);
  }

  @override
  Future<void> signOut() async {
    // Signing out is local, so it works offline too.
    _backend.currentUserId = null;
  }
}

/// Stands in for the name on a Google account: "fresh.student@..." gives
/// ("Fresh", "Student"); a single word gives a first name only.
(String, String) nameFromEmail(String email) {
  final words = email
      .split('@')
      .first
      .split(RegExp('[._-]+'))
      .where((word) => word.isNotEmpty)
      .map((word) => word[0].toUpperCase() + word.substring(1))
      .toList();
  if (words.isEmpty) {
    return ('', '');
  }
  return (words.first, words.skip(1).join(' '));
}
