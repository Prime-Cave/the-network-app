import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/error/failure.dart';

import '../../fake_server.dart';

void main() {
  late FakeServer server;

  setUp(() => server = FakeServer());

  test('sends the access token', () async {
    server.routes['GET /me'] = (_) => ok({'id': 'u1'});
    final session = server.signedIn();
    await session.api.get('/me');
    expect(server.sent.single.headers['authorization'], 'Bearer a1');
  });

  test('refreshes an expired access token once and retries', () async {
    server.routes['GET /me'] = (r) => r.headers['authorization'] == 'Bearer a2'
        ? ok({'id': 'u1'})
        : failWith(401, 'Expired');
    server.routes['POST /auth/refresh'] = (r) {
      expect(r.json, {'refreshToken': 'r1'});
      return ok({'accessToken': 'a2', 'refreshToken': 'r2'});
    };
    final session = server.signedIn();
    expect(await session.api.get('/me'), {'id': 'u1'});
    expect(session.tokens.tokens, (accessToken: 'a2', refreshToken: 'r2'));
  });

  test('calls made at the same moment share one refresh', () async {
    var refreshes = 0;
    server.routes['GET /me'] = (r) => r.headers['authorization'] == 'Bearer a2'
        ? ok({'id': 'u1'})
        : failWith(401, 'Expired');
    server.routes['POST /auth/refresh'] = (_) {
      refreshes += 1;
      return ok({'accessToken': 'a2', 'refreshToken': 'r2'});
    };
    final session = server.signedIn();
    await Future.wait([session.api.get('/me'), session.api.get('/me')]);
    expect(refreshes, 1);
  });

  test('ends the session when the refresh is refused', () async {
    server.routes['GET /me'] = (_) => failWith(401, 'Expired');
    server.routes['POST /auth/refresh'] = (_) => failWith(401, 'Revoked');
    final session = server.signedIn();
    await expectLater(
      session.api.get('/me'),
      throwsA(isA<UnauthorizedFailure>()),
    );
    expect(session.tokens.tokens, isNull);
  });

  test('without a session, says so without calling the server', () async {
    final session = server.signedIn();
    session.tokens.tokens = null;
    await expectLater(
      session.api.get('/me'),
      throwsA(isA<UnauthorizedFailure>()),
    );
    expect(server.sent, isEmpty);
  });

  test("passes on the server's error code", () async {
    server.routes['POST /groups/country'] = (_) => failWith(
      409,
      'You are already in a country group.',
      code: 'country_conflict',
    );
    final session = server.signedIn();
    await expectLater(
      session.api.post('/groups/country', {'countryCode': 'KE'}),
      throwsA(
        isA<ValidationFailure>().having(
          (f) => f.code,
          'code',
          'country_conflict',
        ),
      ),
    );
  });

  test('encodes query parameters', () async {
    server.routes['GET /people/preview'] = (_) => ok(<Object>[]);
    final session = server.signedIn();
    await session.api.get('/people/preview', query: {'interests': 'a,b c'});
    expect(server.sent.single.query, {'interests': 'a,b c'});
  });
}
