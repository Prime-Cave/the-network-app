import 'dart:async';

import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/network/api_client.dart';
import 'package:the_network_app/features/auth/data/token_store.dart';

/// [ApiClient] calls made as the signed-in student.
///
/// Adds the access token to every request. When the server answers 401 the
/// access token has expired: it swaps the refresh token for a new pair once
/// (shared by every call waiting at the same moment) and retries. If the
/// refresh fails too, the session is over: tokens are cleared and
/// [UnauthorizedFailure] is thrown, which sends the app to sign-in.
class AuthorizedApi {
  AuthorizedApi({required ApiClient api, required TokenStore tokens})
    : _api = api,
      _tokens = tokens;

  final ApiClient _api;
  final TokenStore _tokens;
  Future<SessionTokens>? _refreshing;

  Future<Object?> get(String path, {Map<String, String>? query}) =>
      send('GET', _withQuery(path, query));

  Future<Object?> post(String path, [Object? json]) =>
      send('POST', path, json: json ?? const <String, Object?>{});

  Future<Object?> patch(String path, Object json) =>
      send('PATCH', path, json: json);

  Future<Object?> put(String path, Object json) =>
      send('PUT', path, json: json);

  Future<Object?> delete(String path) => send('DELETE', path);

  Future<Object?> send(String method, String path, {Object? json}) async {
    final saved = await _tokens.read();
    if (saved == null) {
      throw const UnauthorizedFailure();
    }
    try {
      return await _api.send(
        method,
        path,
        json: json,
        accessToken: saved.accessToken,
      );
    } on UnauthorizedFailure {
      final fresh = await _refresh(saved.refreshToken);
      return _api.send(
        method,
        path,
        json: json,
        accessToken: fresh.accessToken,
      );
    }
  }

  Future<SessionTokens> _refresh(String refreshToken) {
    return _refreshing ??= () async {
      try {
        final body = await _api.send(
          'POST',
          '/auth/refresh',
          json: {'refreshToken': refreshToken},
        );
        final map = body is Map ? body : const {};
        final access = map['accessToken'];
        final refresh = map['refreshToken'];
        if (access is! String || refresh is! String) {
          throw const UnexpectedFailure();
        }
        final fresh = (accessToken: access, refreshToken: refresh);
        await _tokens.write(fresh);
        return fresh;
      } on UnauthorizedFailure {
        await _tokens.clear();
        rethrow;
      } finally {
        _refreshing = null;
      }
    }();
  }

  static String _withQuery(String path, Map<String, String>? query) {
    if (query == null || query.isEmpty) {
      return path;
    }
    final encoded = Uri(queryParameters: query).query;
    return '$path?$encoded';
  }
}
