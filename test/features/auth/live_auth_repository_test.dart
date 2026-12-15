import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/network/api_client.dart';
import 'package:the_network_app/features/auth/data/google_id_token_source.dart';
import 'package:the_network_app/features/auth/data/live_auth_repository.dart';
import 'package:the_network_app/features/auth/data/token_store.dart';

/// A recorded request.
typedef Sent = ({
  String method,
  String path,
  Map<String, String> headers,
  Object? json,
});

/// Answers requests from [routes] ("POST /auth/google" → handler) and
/// records them in [sent].
class FakeServer {
  final List<Sent> sent = [];
  final Map<String, ApiResponse Function(Sent request)> routes = {};
  bool offline = false;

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
}

class FakeGoogle implements GoogleIdTokenSource {
  String? token = 'google-id-token';
  int signOuts = 0;

  @override
  Future<String> idToken() async {
    final token = this.token;
    if (token == null) {
      throw const CancelledFailure();
    }
    return token;
  }

  @override
  Future<void> signOut() async => signOuts += 1;
}

ApiResponse ok(Object body) => (status: 200, body: jsonEncode(body));

const user = {
  'id': 'u1',
  'email': 'A.Student@alustudent.com',
  'username': 'a.student',
  'firstName': 'Tomi',
  'lastName': 'A',
  'createdAt': '2026-11-12T10:00:00.000Z',
  'image': 'https://lh3.googleusercontent.com/a/photo',
  'isOnboarded': false,
};

void main() {
  late FakeServer server;
  late FakeGoogle google;
  late InMemoryTokenStore tokens;
  late LiveAuthRepository repo;

  setUp(() {
    server = FakeServer();
    google = FakeGoogle();
    tokens = InMemoryTokenStore();
    repo = LiveAuthRepository(
      api: ApiClient(
        baseUrl: Uri.parse('http://api.test'),
        transport: server.call,
      ),
      tokens: tokens,
      google: google,
    );
  });

  group('signInWithGoogle', () {
    test('sends the Google ID token and keeps the session tokens', () async {
      server.routes['POST /auth/google'] = (_) => ok({
        'user': user,
        'isNew': true,
        'accessToken': 'a1',
        'refreshToken': 'r1',
        'expiresIn': 900,
      });

      final profile = await repo.signInWithGoogle();

      expect(server.sent.single.json, {'idToken': 'google-id-token'});
      expect(tokens.tokens, (accessToken: 'a1', refreshToken: 'r1'));
      expect(profile.id, 'u1');
      expect(profile.username, 'a.student');
      expect(profile.email, 'a.student@alustudent.com');
      expect(profile.universityId, 'alu');
      expect(profile.firstName, 'Tomi');
      // Google's photo, from sign-up (spec F1).
      expect(profile.photoUrl, 'https://lh3.googleusercontent.com/a/photo');
      // New users go to onboarding (spec F1).
      expect(profile.onboardingComplete, isFalse);
    });

    test("shows the server's refusal for another domain", () async {
      const refusal =
          'Familiar is for ALU students. '
          'Sign in with your @alustudent.com account.';
      server.routes['POST /auth/google'] = (_) =>
          (status: 403, body: jsonEncode({'message': refusal}));

      await expectLater(
        repo.signInWithGoogle(),
        throwsA(const ValidationFailure(refusal)),
      );
      expect(tokens.tokens, isNull);
      // So the chooser opens again for a different account.
      expect(google.signOuts, 1);
    });

    test('does nothing when the chooser is closed', () async {
      google.token = null;

      await expectLater(
        repo.signInWithGoogle(),
        throwsA(isA<CancelledFailure>()),
      );
      expect(server.sent, isEmpty);
    });

    test('reports being offline', () async {
      server.offline = true;

      await expectLater(
        repo.signInWithGoogle(),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });

  group('restoreSession', () {
    test('is signed out with no saved tokens', () async {
      expect(await repo.restoreSession(), isNull);
      expect(server.sent, isEmpty);
    });

    test('uses a saved access token that still works', () async {
      tokens.tokens = (accessToken: 'a1', refreshToken: 'r1');
      server.routes['GET /me'] = (request) {
        expect(request.headers['authorization'], 'Bearer a1');
        return ok({...user, 'isOnboarded': true});
      };

      final profile = await repo.restoreSession();

      expect(profile?.id, 'u1');
      expect(profile?.onboardingComplete, isTrue);
    });

    test('refreshes an expired access token and keeps the new pair', () async {
      tokens.tokens = (accessToken: 'old', refreshToken: 'r1');
      server.routes['GET /me'] = (request) =>
          request.headers['authorization'] == 'Bearer a2'
          ? ok(user)
          : (status: 401, body: '{"message":"Unauthorized"}');
      server.routes['POST /auth/refresh'] = (request) {
        expect(request.json, {'refreshToken': 'r1'});
        return ok({
          'accessToken': 'a2',
          'refreshToken': 'r2',
          'expiresIn': 900,
        });
      };

      final profile = await repo.restoreSession();

      expect(profile?.id, 'u1');
      expect(tokens.tokens, (accessToken: 'a2', refreshToken: 'r2'));
    });

    test('forgets a session the server has ended', () async {
      tokens.tokens = (accessToken: 'old', refreshToken: 'gone');
      server.routes['GET /me'] = (_) =>
          (status: 401, body: '{"message":"Unauthorized"}');
      server.routes['POST /auth/refresh'] = (_) =>
          (status: 401, body: '{"message":"Session expired"}');

      expect(await repo.restoreSession(), isNull);
      expect(tokens.tokens, isNull);
    });

    test('keeps the tokens when offline, to try again later', () async {
      tokens.tokens = (accessToken: 'a1', refreshToken: 'r1');
      server.offline = true;

      await expectLater(repo.restoreSession(), throwsA(isA<NetworkFailure>()));
      expect(tokens.tokens, isNotNull);
    });
  });

  group('signOut', () {
    test('ends the session on the server and on the device', () async {
      tokens.tokens = (accessToken: 'a1', refreshToken: 'r1');
      server.routes['POST /auth/sign-out'] = (_) => (status: 204, body: '');

      await repo.signOut();

      expect(server.sent.single.json, {'refreshToken': 'r1'});
      expect(tokens.tokens, isNull);
      expect(google.signOuts, 1);
    });

    test('still signs out on the device when offline', () async {
      tokens.tokens = (accessToken: 'a1', refreshToken: 'r1');
      server.offline = true;

      await repo.signOut();

      expect(tokens.tokens, isNull);
    });
  });

  group('ApiClient', () {
    test('joins a list of validation messages', () async {
      server.routes['POST /x'] = (_) => (
        status: 400,
        body: jsonEncode({
          'message': ['idToken must be a string', 'idToken is required'],
        }),
      );
      final api = ApiClient(
        baseUrl: Uri.parse('http://api.test'),
        transport: server.call,
      );

      await expectLater(
        api.send('POST', '/x', json: {}),
        throwsA(
          const ValidationFailure(
            'idToken must be a string idToken is required',
          ),
        ),
      );
    });

    test('hides server errors behind a general message', () async {
      server.routes['GET /x'] = (_) =>
          (status: 500, body: '{"message":"Internal server error"}');
      final api = ApiClient(
        baseUrl: Uri.parse('http://api.test'),
        transport: server.call,
      );

      await expectLater(
        api.send('GET', '/x'),
        throwsA(const UnexpectedFailure()),
      );
    });
  });
}
