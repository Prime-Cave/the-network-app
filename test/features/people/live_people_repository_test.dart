import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/people/data/live_people_repository.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/people/domain/qr_code.dart';

import '../../fake_server.dart';

Map<String, Object?> summary(String id) => {
  'id': id,
  'username': 'maria_hope',
  'name': 'Maria Hope',
  'image': null,
  'profileColor': 3,
  'programme': 'BEL',
  'year': 2,
};

void main() {
  late FakeServer server;
  late LivePeopleRepository people;

  setUp(() {
    server = FakeServer();
    people = LivePeopleRepository(server.signedIn().api);
  });

  test("reads today's intros", () async {
    server.routes['GET /intros/today'] = (_) => ok({
      'date': '2026-11-13',
      'items': [
        {
          'id': 'i1',
          'rank': 1,
          'state': 'shown',
          'user': {...summary('u2'), 'bio': 'Community first.'},
          'reason': {'type': 'event', 'label': 'You were both at Debate night'},
          'sharedInterests': [
            {'id': 'debate', 'label': 'Debate'},
          ],
        },
      ],
    });
    final day = await people.today();
    expect(day.date, '2026-11-13');
    final intro = day.items.single;
    expect(intro.reasonType, IntroReasonType.event);
    expect(intro.reason, 'You were both at Debate night');
    expect(intro.person.programme, 'BEL');
    expect(intro.person.bio, 'Community first.');
    expect(intro.person.profileColor, 3);
    expect(intro.sharedInterests, ['Debate']);
  });

  test('skip and say hi post to the intro', () async {
    server.routes['POST /intros/i1/skip'] = (_) => ok({'state': 'skipped'});
    server.routes['POST /intros/i2/say-hi'] = (_) =>
        ok({'conversationId': 'c1'});
    await people.skipIntro('i1');
    await people.sayHi('i2');
    expect(server.calls, ['POST /intros/i1/skip', 'POST /intros/i2/say-hi']);
  });

  test('search waits for 2 characters', () async {
    server.routes['GET /search/users'] = (_) => ok({
      'items': [summary('u2')],
    });
    expect(await people.search('@m'), isEmpty);
    expect(server.calls, isEmpty);
    final found = await people.search('ma');
    expect(found.single.user.displayName, 'Maria Hope');
    expect(server.sent.last.query, {'q': 'ma'});
  });

  test('places and paged people', () async {
    server.routes['GET /places'] = (_) => ok({
      'items': [
        {
          'id': 'g:1',
          'label': 'BSE · Jan 2025 intake',
          'note': 'n',
          'mine': true,
        },
      ],
    });
    server.routes['GET /places/g%3A1/people'] = (_) => ok({
      'items': [summary('u2')],
      'nextCursor': 'u2',
    });
    final places = await people.places(PlaceCategory.intake);
    expect(server.sent.last.query, {'category': 'intake'});
    expect(places.single.mine, isTrue);
    final page = await people.placePeople('g:1', cursor: 'u1');
    expect(server.sent.last.query, {'cursor': 'u1'});
    expect(page.nextCursor, 'u2');
  });

  test(
    "an event you didn't go to is refused with the server's words",
    () async {
      server.routes['GET /places/e%3A1/people'] = (_) =>
          failWith(403, 'Only people who went can see who was there.');
      await expectLater(
        people.placePeople('e:1'),
        throwsA(
          const ValidationFailure(
            'Only people who went can see who was there.',
          ),
        ),
      );
    },
  );

  test('QR: shows a code and reports an expired one', () async {
    server.routes['GET /me/qr-token'] = (_) => ok({
      'token': 'tok',
      'payload': 'thenetwork://add/tok',
      'expiresAt': '2026-11-13T10:10:00.000Z',
    });
    final code = await people.myQrCode();
    expect(code.payload, 'thenetwork://add/tok');

    server.routes['POST /qr/resolve'] = (_) =>
        failWith(404, qrExpiredMessage, code: 'qr_expired');
    await expectLater(
      people.resolveQr(code.payload),
      throwsA(const NotFoundFailure(qrExpiredMessage)),
    );
    expect(server.sent.last.json, {'token': 'thenetwork://add/tok'});

    server.routes['POST /qr/resolve'] = (_) => ok({
      'user': {...summary('u2'), 'club': 'Debate club'},
      'isMe': false,
      'following': true,
    });
    final found = await people.resolveQr(code.payload);
    expect(found.club, 'Debate club');
    expect(found.following, isTrue);
  });

  test('joins an open group from Find', () async {
    server.routes['POST /groups/grp-1/join'] = (_) => ok({'joined': true});

    await people.joinPlace('g:grp-1');

    expect(server.calls.last, 'POST /groups/grp-1/join');
    expect(people.joinPlace('e:event-1'), throwsA(isA<ValidationFailure>()));
  });
}
