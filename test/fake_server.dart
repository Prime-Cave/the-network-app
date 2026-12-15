import 'dart:convert';
import 'dart:io';

import 'package:the_network_app/core/network/api_client.dart';
import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/auth/data/token_store.dart';

/// A recorded request.
typedef ServerRequest = ({
  String method,
  String path,
  Map<String, String> query,
  Map<String, String> headers,
  Object? json,
});

/// A stand-in for the API: answers from [routes] ("GET /me" → handler) and
/// records every request in [sent].
class FakeServer {
  final List<ServerRequest> sent = [];
  final Map<String, ApiResponse Function(ServerRequest request)> routes = {};
  bool offline = false;

  /// Requests other than the token refresh, as "METHOD /path".
  List<String> get calls => [
    for (final r in sent)
      if (r.path != '/auth/refresh') '${r.method} ${r.path}',
  ];

  Future<ApiResponse> call(
    String method,
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) async {
    if (offline) {
      throw const SocketException('offline');
    }
    final request = (
      method: method,
      path: uri.path,
      query: uri.queryParameters,
      headers: headers,
      json: body == null ? null : jsonDecode(body),
    );
    sent.add(request);
    final handler = routes['$method ${uri.path}'];
    if (handler == null) {
      return (status: 404, body: '{"message":"Not found"}');
    }
    return handler(request);
  }

  ApiClient client() =>
      ApiClient(baseUrl: Uri.parse('http://api.test'), transport: call);

  /// An [AuthorizedApi] already signed in with tokens "a1" / "r1".
  ({AuthorizedApi api, InMemoryTokenStore tokens}) signedIn() {
    final tokens = InMemoryTokenStore()
      ..tokens = (accessToken: 'a1', refreshToken: 'r1');
    return (api: AuthorizedApi(api: client(), tokens: tokens), tokens: tokens);
  }
}

ApiResponse ok([Object? body]) =>
    (status: 200, body: body == null ? '' : jsonEncode(body));

ApiResponse failWith(int status, String message, {String? code}) => (
  status: status,
  body: jsonEncode({'message': message, if (code != null) 'code': code}),
);

/// `GET /me` as the API sends it.
Map<String, Object?> meJson({
  String id = 'u1',
  String username = 'ada',
  Map<String, Object?> settings = const {},
  Object? venture,
}) => {
  'id': id,
  'email': 'ada@alustudent.com',
  'username': username,
  'name': 'Ada L',
  'firstName': 'Ada',
  'lastName': 'L',
  'image': 'https://example.com/a.webp',
  'bio': 'Building things',
  'profileColor': 4,
  'programme': 'BSE',
  'intake': {'id': 'BSE-2025-01', 'label': 'BSE · Jan 2025'},
  'intakeMonth': '2025-01',
  'year': 2,
  'countryCode': 'NG',
  'links': ['https://example.com'],
  'interests': [
    {'id': 'coding', 'label': 'Coding'},
    {'id': 'design', 'label': 'Design'},
  ],
  'venture': venture,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'isOnboarded': true,
  'usernameChangeAvailableAt': null,
  'settings': settings,
  'stats': {'followers': 3, 'following': 5, 'streaks': 1},
};
