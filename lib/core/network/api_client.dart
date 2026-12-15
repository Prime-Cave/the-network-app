import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:the_network_app/core/error/failure.dart';

/// A raw HTTP response: status code and body text.
typedef ApiResponse = ({int status, String body});

/// Sends one HTTP request. The app uses [dartIoTransport]; tests pass a fake.
typedef HttpTransport =
    Future<ApiResponse> Function(
      String method,
      Uri uri,
      Map<String, String> headers,
      String? body,
    );

/// A [HttpTransport] built on `dart:io`, so the app needs no HTTP package.
HttpTransport dartIoTransport({
  Duration timeout = const Duration(seconds: 20),
}) {
  final client = HttpClient()..connectionTimeout = timeout;
  return (method, uri, headers, body) async {
    final request = await client.openUrl(method, uri).timeout(timeout);
    headers.forEach(request.headers.set);
    if (body != null) {
      request.add(utf8.encode(body));
    }
    final response = await request.close().timeout(timeout);
    final text = await response.transform(utf8.decoder).join().timeout(timeout);
    return (status: response.statusCode, body: text);
  };
}

/// JSON over HTTP against the API at [baseUrl].
///
/// Throws only [Failure]s: no connection is a [NetworkFailure], 401 an
/// [UnauthorizedFailure], 404 a [NotFoundFailure], other 4xx a
/// [ValidationFailure] carrying the server's message, and anything else an
/// [UnexpectedFailure].
class ApiClient {
  ApiClient({required Uri baseUrl, required HttpTransport transport})
    : _baseUrl = baseUrl,
      _transport = transport;

  final Uri _baseUrl;
  final HttpTransport _transport;

  /// Sends [method] to [path] and returns the decoded JSON body, or null for
  /// an empty one. [accessToken] goes in the Authorization header.
  Future<Object?> send(
    String method,
    String path, {
    Object? json,
    String? accessToken,
  }) async {
    final uri = _baseUrl.resolve(path);
    final headers = {
      HttpHeaders.acceptHeader: 'application/json',
      if (json != null) HttpHeaders.contentTypeHeader: 'application/json',
      if (accessToken != null)
        HttpHeaders.authorizationHeader: 'Bearer $accessToken',
    };

    final ApiResponse response;
    try {
      response = await _transport(
        method,
        uri,
        headers,
        json == null ? null : jsonEncode(json),
      );
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on HttpException {
      throw const NetworkFailure();
    }

    final body = _decode(response.body);
    final status = response.status;
    if (status >= 200 && status < 300) {
      return body;
    }
    final message = _messageOf(body);
    if (status == 401) {
      throw const UnauthorizedFailure();
    }
    if (status == 404) {
      // A 404 with a code (such as `qr_expired`) has a message for people.
      throw message != null && _codeOf(body) != null
          ? NotFoundFailure(message)
          : const NotFoundFailure();
    }
    if (status >= 400 && status < 500 && message != null) {
      throw ValidationFailure(message, code: _codeOf(body));
    }
    throw const UnexpectedFailure();
  }

  static Object? _decode(String text) {
    if (text.trim().isEmpty) {
      return null;
    }
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  static String? _codeOf(Object? body) {
    final code = body is Map ? body['code'] : null;
    return code is String && code.isNotEmpty ? code : null;
  }

  /// The server's `message`, which Nest sends as a string or, for
  /// validation errors, a list of strings.
  static String? _messageOf(Object? body) {
    if (body is! Map) {
      return null;
    }
    final message = body['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
    if (message is List && message.isNotEmpty) {
      return message.join(' ');
    }
    return null;
  }
}
