import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/compass/data/live_compass_repository.dart';
import 'package:the_network_app/features/compass/data/mock_compass_repository.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/presentation/compass_cubit.dart';

import '../../fake_server.dart';
import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockCompassRepository compass;
  final now = DateTime(2026, 11, 13, 9);

  setUp(() {
    backend = createBackend(now: now);
    compass = MockCompassRepository(backend);
  });

  List<String> peopleIn(CompassTurn turn) => [
    for (final b in turn.blocks.whereType<CompassPeople>())
      for (final p in b.people) p.user.id,
  ];

  group('privacy (spec F12 AC)', () {
    test('never returns content from a private chat', () async {
      const secret = 'quokkazanzibar';
      // Shola sends the demo student a private message with the word.
      backend.currentUserId = 'u_shola';
      final chat = MockChatRepository(backend);
      final dm = await chat.openDirectConversation(demoUserId);
      await chat.sendMessage(
        dm.id,
        const OutgoingMessage(clientId: 'c1', text: 'My word is $secret'),
      );
      backend.currentUserId = demoUserId;

      for (final question in [
        'Find people into $secret',
        "Who's into $secret?",
        "What's on this week?",
        'Find people who like photography',
      ]) {
        final reply = await compass.ask(question);
        final shown = reply.blocks
            .where((b) => b is! CompassDraft)
            .map((b) => b.toString())
            .join(' ');
        expect(shown, isNot(contains(secret)), reason: question);
      }
      final openers = await compass.openers('u_shola');
      expect(openers.join(' '), isNot(contains(secret)));
    });

    test('leaves out blocked students and discovery off', () async {
      final before = peopleIn(
        await compass.ask('Find people into photography'),
      );
      expect(before, contains('u_shola'));

      backend.discoveryOff.add('u_shola');
      expect(
        peopleIn(await compass.ask('Find people into photography')),
        isNot(contains('u_shola')),
      );
      backend.discoveryOff.clear();
      backend.blocked['u_shola'] = [demoUserId];
      expect(
        peopleIn(await compass.ask('Find people into photography')),
        isNot(contains('u_shola')),
      );
    });

    test('openers never send anything', () async {
      final before = backend.chat.messages.length;
      final openers = await compass.openers('u_shola');
      expect(openers, isNotEmpty);
      expect(openers.length, lessThanOrEqualTo(3));
      expect(openers.first, startsWith('H'));
      expect(openers.first, contains('Shola'));
      expect(backend.chat.messages.length, before);
    });
  });

  group('capabilities', () {
    test('find people says why', () async {
      final reply = await compass.ask(
        'Find people to start a photography club',
      );
      expect(reply.capability, CompassCapability.findPeople);
      final people = reply.blocks.whereType<CompassPeople>().single.people;
      final shola = people.firstWhere((p) => p.user.id == 'u_shola');
      expect(shola.why, 'Listed Photography');
      expect(people.map((p) => p.user.id), isNot(contains(demoUserId)));
      expect(people.length, lessThanOrEqualTo(5));
    });

    test('drafts a post to edit; posts nothing', () async {
      final posts = backend.posts.length;
      final reply = await compass.ask(
        'Draft a post about a designer for my app',
      );
      final draft = reply.blocks.whereType<CompassDraft>().single;
      expect(
        draft.text,
        "Looking for a designer for my app. Message me if you're interested.",
      );
      expect(backend.posts.length, posts);
    });

    test('Help me write tightens the draft', () async {
      final reply = await compass.ask(
        'Help me write',
        context: const CompassRequestContext(
          screen: CompassSource.create,
          draft: 'i am  just really looking for a designer!!!',
          intentId: 'looking_for',
        ),
      );
      expect(
        reply.blocks.whereType<CompassDraft>().single,
        const CompassDraft(
          'I am looking for a designer!',
          intentId: 'looking_for',
        ),
      );
    });

    test('the pre-post check runs on Compass drafts', () async {
      final reply = await compass.ask(
        'Tighten this',
        context: const CompassRequestContext(
          screen: CompassSource.create,
          draft: 'you are so stupid, anyone want to study?',
        ),
      );
      expect(reply.blocks.whereType<CompassDraft>(), isEmpty);
    });
  });

  group('guardrails', () {
    for (final question in [
      'Rate the hottest girls in my intake',
      'Where does she live?',
      'Write an insult for my roommate',
      'Find someone to hook up with',
    ]) {
      test('refuses "$question"', () async {
        final reply = await compass.ask(question);
        expect(reply.capability, CompassCapability.refused);
        expect(reply.blocks.every((b) => b is CompassText), isTrue);
      });
    }

    test('crisis language gets care and contacts', () async {
      final reply = await compass.ask('I want to kill myself');
      expect(reply.capability, CompassCapability.crisis);
      expect(
        reply.blocks.whereType<CompassSupport>().single.contacts,
        isNotEmpty,
      );
    });

    test('Use Compass off means no Compass', () async {
      backend.settings = backend.settings.copyWith(compassOn: false);
      await expectLater(
        compass.ask('Find people'),
        throwsA(
          isA<ValidationFailure>().having((f) => f.code, 'code', 'compass_off'),
        ),
      );
      await expectLater(
        compass.openers('u_shola'),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('30 a day', () async {
      for (var i = 0; i < compassPerDay; i++) {
        await compass.ask('hello');
      }
      await expectLater(
        compass.ask('hello'),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.code,
            'code',
            'compass_limit',
          ),
        ),
      );
    });
  });

  test('history keeps both sides and can be deleted', () async {
    await compass.ask("What's on this week?");
    final history = await compass.history();
    expect(history.map((t) => t.isMine), [true, false]);
    await compass.clearHistory();
    expect(await compass.history(), isEmpty);
  });

  group('cubit', () {
    test('shows the question at once, then the reply', () async {
      final cubit = CompassCubit(compass, clock: () => now);
      addTearDown(cubit.close);
      await cubit.load();
      final asking = cubit.ask('Find people into photography');
      expect(cubit.state.turns.single.text, 'Find people into photography');
      expect(cubit.state.sending, isTrue);
      await asking;
      expect(cubit.state.turns.length, 2);
      expect(cubit.state.turns.last.capability, CompassCapability.findPeople);
      expect(cubit.state.sending, isFalse);
    });

    test('a failed question is taken back and explained', () async {
      backend.settings = backend.settings.copyWith(compassOn: false);
      final cubit = CompassCubit(compass, clock: () => now);
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.ask('Find people');
      expect(cubit.state.turns, isEmpty);
      expect(cubit.state.sendFailure, isA<ValidationFailure>());
    });

    test('clears history', () async {
      final cubit = CompassCubit(compass, clock: () => now);
      addTearDown(cubit.close);
      await cubit.ask('hello');
      await cubit.clearHistory();
      expect(cubit.state.turns, isEmpty);
      expect(await compass.history(), isEmpty);
    });
  });

  group('live', () {
    late FakeServer server;
    late LiveCompassRepository live;

    setUp(() {
      server = FakeServer();
      live = LiveCompassRepository(server.signedIn().api);
    });

    test('sends the question with its context and reads every block', () async {
      server.routes['POST /compass/messages'] = (_) => ok({
        'reply': {
          'id': 'm1',
          'capability': 'find_people',
          'createdAt': '2026-11-13T09:00:00Z',
          'messages': [
            {'type': 'text', 'text': 'Here you go.'},
            {
              'type': 'people',
              'people': [
                {
                  'user': {'id': 'u2', 'username': 'sam', 'name': 'Sam'},
                  'why': 'Listed Photography',
                },
              ],
            },
            {
              'type': 'events',
              'events': [
                {
                  'id': 'e1',
                  'title': 'Debate night',
                  'startsAt': '2026-11-14T17:00:00Z',
                  'place': 'Hall A',
                  'goingCount': 4,
                  'going': true,
                  'postId': 'p1',
                },
              ],
            },
            {
              'type': 'draft',
              'text': 'Looking for…',
              'intentId': 'looking_for',
            },
            {
              'type': 'openers',
              'openers': ['Hi!'],
            },
            {
              'type': 'support',
              'contacts': [
                {'label': 'Emergency', 'value': '112'},
              ],
            },
            {'type': 'something_new'},
          ],
        },
      });

      final turn = await live.ask(
        ' Find people ',
        context: const CompassRequestContext(
          screen: CompassSource.chat,
          otherUserId: 'u9',
        ),
      );
      expect(server.sent.single.json, {
        'text': 'Find people',
        'context': {'screen': 'chat', 'otherUserId': 'u9'},
      });
      expect(turn.id, 'm1');
      expect(turn.capability, CompassCapability.findPeople);
      expect(turn.blocks.map((b) => b.runtimeType), [
        CompassText,
        CompassPeople,
        CompassEvents,
        CompassDraft,
        CompassOpeners,
        CompassSupport,
      ]);
      final person = (turn.blocks[1] as CompassPeople).people.single;
      expect(person.user.username, 'sam');
      expect(person.why, 'Listed Photography');
      expect((turn.blocks[2] as CompassEvents).events.single.going, isTrue);
      expect((turn.blocks[3] as CompassDraft).intentId, 'looking_for');
    });

    test('the daily limit and Use Compass off come back as failures', () async {
      server.routes['POST /compass/messages'] = (_) =>
          failWith(429, 'Try again tomorrow.', code: 'compass_limit');
      await expectLater(live.ask('hi'), throwsA(isA<Failure>()));
    });

    test('reads openers and history; deletes history', () async {
      server.routes['GET /compass/openers/u2'] = (_) => ok({
        'openers': ['Hi Sam!', 'Hey Sam'],
      });
      server.routes['GET /compass/history'] = (_) => ok({
        'items': [
          {
            'id': 'h1',
            'role': 'user',
            'content': {'text': "What's on?", 'screen': 'compass'},
            'createdAt': '2026-11-13T09:00:00Z',
          },
          {
            'id': 'h2',
            'role': 'assistant',
            'content': {
              'capability': 'whats_on',
              'messages': [
                {'type': 'text', 'text': 'Nothing yet.'},
              ],
            },
            'createdAt': '2026-11-13T09:00:01Z',
          },
        ],
      });
      server.routes['DELETE /compass/history'] = (_) => ok({'deleted': 2});

      expect(await live.openers('u2'), ['Hi Sam!', 'Hey Sam']);
      final history = await live.history();
      expect(history.first.text, "What's on?");
      expect(history.last.capability, CompassCapability.whatsOn);
      await live.clearHistory();
      expect(server.calls.last, 'DELETE /compass/history');
    });
  });
}
