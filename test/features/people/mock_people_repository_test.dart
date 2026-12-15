import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_event_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/people/domain/qr_code.dart';

import '../../helpers.dart';

void main() {
  late DateTime now;
  late MockBackend backend;
  late MockPeopleRepository people;

  setUp(() {
    now = DateTime.utc(2026, 11, 12, 8);
    backend = MockBackend(latency: Duration.zero, clock: () => now)
      ..currentUserId = demoUserId;
    addTearDown(backend.dispose);
    people = MockPeopleRepository(backend);
  });

  group("today's three (F6)", () {
    test('every reason shown is true for both students', () async {
      final day = await people.today();
      expect(day.items, isNotEmpty);
      expect(day.items.length, lessThanOrEqualTo(3));
      final me = backend.users[demoUserId]!;
      for (final intro in day.items) {
        final them = backend.users[intro.person.id]!;
        final truth = backend.people.reasonsBetween(me, them);
        expect(truth.map((r) => r.label), contains(intro.reason));
        expect(truth.first.label, intro.reason, reason: 'strongest first');
      }
    });

    test('is the same three all day, and new ones tomorrow', () async {
      final first = await people.today();
      final again = await people.today();
      expect(again, first);
      now = now.add(const Duration(days: 1));
      final tomorrow = await people.today();
      expect(tomorrow.date, isNot(first.date));
    });

    test(
      'a blocked person never appears, even after the day is made',
      () async {
        final before = await people.today();
        final blockedId = before.items.first.person.id;
        backend.blocked[blockedId] = [demoUserId];
        final after = await people.today();
        expect(after.items.map((i) => i.person.id), isNot(contains(blockedId)));

        now = now.add(const Duration(days: 1));
        final tomorrow = await people.today();
        expect(
          tomorrow.items.map((i) => i.person.id),
          isNot(contains(blockedId)),
        );
      },
    );

    test("skipped people don't return for 30 days", () async {
      final first = await people.today();
      final skipped = first.items.first;
      await people.skipIntro(skipped.id);

      for (final days in [1, 10, 29]) {
        now = DateTime.utc(2026, 11, 12, 8).add(Duration(days: days));
        final day = await people.today();
        expect(
          day.items.map((i) => i.person.id),
          isNot(contains(skipped.person.id)),
          reason: 'day $days',
        );
      }
      now = DateTime.utc(2026, 11, 12, 8).add(const Duration(days: 31));
      final later = await people.today();
      expect(later.items.map((i) => i.person.id), contains(skipped.person.id));
    });

    test('leaves out people who turned discovery off', () async {
      final first = await people.today();
      final hidden = first.items.first.person.id;
      backend.discoveryOff.add(hidden);
      final after = await people.today();
      expect(after.items.map((i) => i.person.id), isNot(contains(hidden)));
    });

    test('you can only act on your own intros', () async {
      await expectLater(
        people.skipIntro('i_nope'),
        throwsA(isA<NotFoundFailure>()),
      );
    });
  });

  group('Find (F7)', () {
    EventRecord event({required Set<String> going, int daysAgo = 2}) {
      final record = EventRecord(
        id: 'e_test_$daysAgo',
        hostId: 'u_kenny',
        title: 'Debate night',
        description: '',
        location: 'Hall',
        startTime: now.subtract(Duration(days: daysAgo)),
        createdAt: now.subtract(const Duration(days: 20)),
        attendeeIds: going,
      );
      backend.events.events.add(record);
      return record;
    }

    test('a student who did not go to an event cannot see who went', () async {
      final e = event(going: {'u_kenny', 'u_maria'});
      await expectLater(
        people.placePeople('event:${e.id}'),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.code,
            'code',
            'not_attendee',
          ),
        ),
      );
      e.attendeeIds.add(demoUserId);
      final page = await people.placePeople('event:${e.id}');
      expect(page.items.map((p) => p.id).toSet(), {'u_kenny', 'u_maria'});
    });

    test('event lists close 14 days after the event', () async {
      final e = event(going: {demoUserId, 'u_kenny'}, daysAgo: 15);
      final places = await people.places(PlaceCategory.event);
      expect(places.map((p) => p.id), isNot(contains('event:${e.id}')));
      await expectLater(
        people.placePeople('event:${e.id}'),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('opens on your own intake and hides discovery-off people', () async {
      // Maria joins the demo student's programme and intake.
      backend.users['u_maria'] = backend.users['u_maria']!.copyWith(
        programme: backend.users[demoUserId]!.programme,
      );
      final places = await people.places(PlaceCategory.intake);
      expect(places.first.mine, isTrue);
      expect(places.first.label, 'BSE · Jan 2026 intake');
      var page = await people.placePeople(places.first.id);
      expect(page.items.map((p) => p.id), contains('u_maria'));
      backend.discoveryOff.add('u_maria');
      page = await people.placePeople(places.first.id);
      expect(page.items.map((p) => p.id), isNot(contains('u_maria')));
    });

    test('search needs 2 characters and never shows blocked people', () async {
      expect(await people.search('m'), isEmpty);
      expect((await people.search('@mar')).map((p) => p.id), ['u_maria']);
      backend.blocked[demoUserId] = ['u_maria'];
      expect(await people.search('mar'), isEmpty);
    });
  });

  group('QR (F9)', () {
    test('the code carries a token, never an id or email', () async {
      final code = await people.myQrCode();
      expect(code.payload, '$qrScheme${code.token}');
      expect(code.payload, isNot(contains(demoUserId)));
      expect(code.payload, isNot(contains('@')));
      expect(code.expiresAt, now.add(const Duration(minutes: 10)));
    });

    test('someone else scanning it finds you', () async {
      final code = await people.myQrCode();
      backend.currentUserId = 'u_maria';
      final found = await people.resolveQr(code.payload);
      expect(found.person.id, demoUserId);
      expect(found.isMe, isFalse);
    });

    test('an expired code says so', () async {
      final code = await people.myQrCode();
      now = now.add(const Duration(minutes: 11));
      await expectLater(
        people.resolveQr(code.payload),
        throwsA(const NotFoundFailure(qrExpiredMessage)),
      );
    });

    test('a blocked student cannot add you', () async {
      final code = await people.myQrCode();
      backend
        ..blocked[demoUserId] = ['u_maria']
        ..currentUserId = 'u_maria';
      await expectLater(
        people.resolveQr(code.payload),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });
}
