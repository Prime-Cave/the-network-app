import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/network/api_client.dart';
import 'package:the_network_app/features/auth/data/google_id_token_source.dart';
import 'package:the_network_app/features/auth/data/token_store.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/auth/domain/auth_repository.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// [AuthRepository] against the API (spec F1).
///
/// Google gives the app an ID token; `POST /auth/google` checks it on the
/// server, refuses anything but the university's domain, and answers with a
/// 15-minute access token and a 30-day refresh token. Both are kept in
/// [TokenStore] so a relaunch keeps the session. The refresh token rotates
/// on every use.
class LiveAuthRepository implements AuthRepository {
  LiveAuthRepository({
    required ApiClient api,
    required TokenStore tokens,
    required GoogleIdTokenSource google,
  }) : _api = api,
       _tokens = tokens,
       _google = google;

  final ApiClient _api;
  final TokenStore _tokens;
  final GoogleIdTokenSource _google;

  @override
  Future<UserProfile?> restoreSession() async {
    final saved = await _tokens.read();
    if (saved == null) {
      return null;
    }
    try {
      return await _me(saved.accessToken);
    } on UnauthorizedFailure {
      // The access token has expired: swap the refresh token for new ones.
    }
    try {
      final fresh = await _refresh(saved.refreshToken);
      return await _me(fresh.accessToken);
    } on UnauthorizedFailure {
      // The session has ended (expired, signed out elsewhere, or revoked).
      await _tokens.clear();
      return null;
    }
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    final idToken = await _google.idToken();
    final Object? body;
    try {
      body = await _api.send(
        'POST',
        '/auth/google',
        json: {'idToken': idToken},
      );
    } on Failure {
      // Let the student pick another account next time.
      await _google.signOut();
      rethrow;
    }
    final json = _asMap(body);
    await _tokens.write(_tokensFrom(json));
    return userProfileFromJson(_asMap(json['user']));
  }

  @override
  Future<void> signOut() async {
    final saved = await _tokens.read();
    // Signing out works offline: the local session always ends, and the
    // server-side one is ended when the server can be reached.
    await _tokens.clear();
    await _google.signOut().catchError((_) {});
    if (saved != null) {
      try {
        await _api.send(
          'POST',
          '/auth/sign-out',
          json: {'refreshToken': saved.refreshToken},
        );
      } on Failure {
        // Expired or offline: nothing more to do.
      }
    }
  }

  Future<UserProfile> _me(String accessToken) async {
    final body = await _api.send('GET', '/me', accessToken: accessToken);
    return userProfileFromJson(_asMap(body));
  }

  Future<SessionTokens> _refresh(String refreshToken) async {
    final body = await _api.send(
      'POST',
      '/auth/refresh',
      json: {'refreshToken': refreshToken},
    );
    final fresh = _tokensFrom(_asMap(body));
    await _tokens.write(fresh);
    return fresh;
  }

  static SessionTokens _tokensFrom(Map<String, Object?> json) {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    if (access is! String || refresh is! String) {
      throw const UnexpectedFailure();
    }
    return (accessToken: access, refreshToken: refresh);
  }

  static Map<String, Object?> _asMap(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    throw const UnexpectedFailure();
  }
}
