import 'package:google_sign_in/google_sign_in.dart';
import 'package:the_network_app/core/error/failure.dart';

/// Opens Google's account chooser and returns an ID token for the server.
abstract interface class GoogleIdTokenSource {
  /// Throws [CancelledFailure] if the student closes the chooser.
  Future<String> idToken();

  /// Forgets the chosen account, so the chooser shows next time.
  Future<void> signOut();
}

/// [GoogleIdTokenSource] backed by the `google_sign_in` plugin.
///
/// [serverClientId] is the Web client the server verifies tokens against.
/// [hostedDomain] only narrows the chooser; the server makes the real check.
class PluginGoogleIdTokenSource implements GoogleIdTokenSource {
  PluginGoogleIdTokenSource({
    required this.serverClientId,
    this.clientId,
    this.hostedDomain,
  });

  final String serverClientId;
  final String? clientId;
  final String? hostedDomain;

  Future<void>? _initialized;

  Future<void> _ensureInitialized() {
    return _initialized ??= GoogleSignIn.instance.initialize(
      clientId: clientId,
      serverClientId: serverClientId,
      hostedDomain: hostedDomain,
    );
  }

  @override
  Future<String> idToken() async {
    await _ensureInitialized();
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const CancelledFailure();
      }
      throw const UnexpectedFailure(
        "Google sign-in didn't work. Please try again.",
      );
    }
    final token = account.authentication.idToken;
    if (token == null) {
      throw const UnexpectedFailure(
        "Google sign-in didn't work. Please try again.",
      );
    }
    return token;
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    await GoogleSignIn.instance.signOut();
  }
}
