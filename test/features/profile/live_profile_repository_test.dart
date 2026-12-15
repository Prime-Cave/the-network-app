import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/profile/data/live_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/domain/university.dart';

import '../../fake_server.dart';

void main() {
  late FakeServer server;
  late LiveProfileRepository repository;

  setUp(() {
    server = FakeServer();
    server.routes['GET /me'] = (_) => ok(meJson());
    repository = LiveProfileRepository(server.signedIn().api);
  });

  group('reading profiles', () {
    test('maps /me onto the profile', () async {
      server.routes['GET /users/u1'] = (_) => ok({...meJson(), 'isMe': true});
      final me = await repository.getProfile('u1');
      expect(me.username, 'ada');
      expect(me.programme, 'BSc. Software Engineering (BSE)');
      expect(me.intake, '2025-01');
      expect(me.year, 2);
      expect(me.interests, ['Coding', 'Design']);
      expect(me.followersCount, 3);
      expect(me.streaksCount, 1);
      expect(me.profileColor, 4);
      expect(me.universityId, Universities.alu.id);
    });

    test("shows someone else's shared context and relationship", () async {
      server.routes['GET /users/u2'] = (_) => ok({
        ...meJson(id: 'u2', username: 'kenny'),
        'email': null,
        'isMe': false,
        'stats': {'followers': 1, 'following': 0},
        'sharedContext': {
          'contexts': [
            {'type': 'event', 'label': 'You were both at Demo day'},
            {'type': 'interest', 'label': 'You both like Coding'},
          ],
          'sharedInterests': [
            {'id': 'coding', 'label': 'Coding'},
          ],
        },
        'relationship': {
          'following': true,
          'followedBy': true,
          'blockedByMe': false,
          'conversationId': null,
        },
      });
      final them = await repository.getProfile('u2');
      expect(them.sharedContext, [
        'You were both at Demo day',
        'You both like Coding',
      ]);
      expect(them.isFollowedByMe, isTrue);
      expect(them.followsMe, isTrue);
      expect(them.email, '');
    });

    test('a blocked profile is not found', () async {
      server.routes['GET /users/u3'] = (_) => failWith(404, 'Not Found');
      await expectLater(
        repository.getProfile('u3'),
        throwsA(isA<NotFoundFailure>()),
      );
    });
  });

  test(
    'onboarding sends programme code, intake, interest ids and country',
    () async {
      server.routes['PATCH /me'] = (_) => ok(meJson());
      server.routes['POST /me/onboarding'] = (_) => ok(meJson());
      server.routes['POST /groups/country'] = (_) => ok({'groupId': 'g1'});
      await repository.completeOnboarding(
        const OnboardingData(
          firstName: 'Ada',
          lastName: 'L',
          universityId: 'alu',
          programme: 'International Business and Trade (IBT)',
          intake: '2025-09',
          countryCode: 'ke',
          bio: 'Hi',
          interests: ['Football', 'Fintech', 'Design'],
          skills: [],
          year: 3,
        ),
      );
      final onboarding = server.sent.firstWhere(
        (r) => r.path == '/me/onboarding',
      );
      expect(onboarding.json, {
        'programme': 'IBT',
        'intakeMonth': '2025-09',
        'year': 3,
        'countryCode': 'KE',
        'interestIds': ['football', 'fintech', 'design'],
      });
      final country = server.sent.firstWhere(
        (r) => r.path == '/groups/country',
      );
      expect(country.json, {'countryCode': 'KE'});
    },
  );

  test('changing country confirms the move to the new country group', () async {
    server.routes['PATCH /me'] = (_) => ok(meJson());
    server.routes['POST /groups/country'] = (_) => ok({'groupId': 'g2'});
    await repository.updateProfile(
      const ProfileUpdate(
        username: 'ada',
        firstName: 'Ada',
        lastName: 'L',
        universityId: 'alu',
        programme: 'BSc. Software Engineering (BSE)',
        bio: '',
        links: [],
        countryCode: 'GH',
      ),
    );
    final country = server.sent.firstWhere((r) => r.path == '/groups/country');
    expect(country.json, {'countryCode': 'GH', 'confirmLeave': true});
    // The username didn't change, so it isn't sent.
    expect(server.calls, isNot(contains('PATCH /me/username')));
  });

  test('a new username goes to its own endpoint', () async {
    server.routes['PATCH /me'] = (_) => ok(meJson());
    server.routes['PATCH /me/username'] = (_) => failWith(
      400,
      'You can change your username again on 2026-12-01.',
      code: 'username_cooldown',
    );
    await expectLater(
      repository.updateProfile(
        const ProfileUpdate(
          username: 'new.ada',
          firstName: 'Ada',
          lastName: 'L',
          universityId: 'alu',
          programme: 'BSc. Software Engineering (BSE)',
          bio: '',
          links: [],
        ),
      ),
      throwsA(
        isA<ValidationFailure>().having(
          (f) => f.code,
          'code',
          'username_cooldown',
        ),
      ),
    );
  });

  test('reads the checklist', () async {
    server.routes['GET /me/profile-completeness'] = (_) => ok({
      'items': [
        {'id': 'photo', 'done': true},
        {'id': 'bio', 'done': false},
        {'id': 'interests', 'done': true},
        {'id': 'venture', 'done': false},
        {'id': 'groups', 'done': false},
      ],
      'done': 2,
      'total': 5,
      'hidden': false,
    });
    final result = await repository.getCompleteness();
    expect(result.doneCount, 2);
    expect(result.isDone(ChecklistItem.photo), isTrue);
    expect(result.isDone(ChecklistItem.bio), isFalse);
    expect(result.showChecklist, isTrue);
  });

  test(
    'saves a venture, refusing a bad one before calling the server',
    () async {
      server.routes['PUT /me/venture'] = (_) => ok({});
      server.routes['GET /me'] = (_) => ok(
        meJson(
          venture: {
            'id': 'v1',
            'name': 'Kora',
            'oneLiner': 'Savings for students',
            'stage': 'pilot',
            'logoUrl': null,
            'url': 'https://kora.app',
            'lookingFor': 'a designer',
          },
        ),
      );
      final me = await repository.saveVenture(
        const ProfileVenture(
          name: ' Kora ',
          oneLiner: 'Savings for students',
          stage: VentureStage.pilot,
          url: 'https://kora.app',
          lookingFor: 'a designer',
        ),
      );
      expect(me.venture?.stage, VentureStage.pilot);
      final put = server.sent.firstWhere((r) => r.path == '/me/venture');
      expect((put.json! as Map)['name'], 'Kora');

      server.sent.clear();
      await expectLater(
        repository.saveVenture(
          const ProfileVenture(
            name: 'x',
            stage: VentureStage.idea,
            url: 'javascript:alert(1)',
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );
      expect(server.sent, isEmpty);
    },
  );

  test('the tray asks for interest ids', () async {
    server.routes['GET /people/preview'] = (_) => ok([
      {'id': 'u2', 'username': 'kenny', 'name': 'Kenny L', 'image': null},
    ]);
    final people = await repository.previewByInterests(['Football', 'Design']);
    expect(server.sent.single.query, {'interests': 'football,design'});
    expect(people.single.displayName, 'Kenny L');
    expect(await repository.previewByInterests(const []), isEmpty);
  });

  test('block, unblock and the blocked list', () async {
    server.routes['POST /blocks'] = (_) => ok({'blocked': true});
    server.routes['DELETE /blocks/u2'] = (_) => ok({'blocked': false});
    server.routes['GET /blocks'] = (_) => ok([
      {'id': 'u2', 'username': 'kenny', 'name': 'Kenny L', 'image': null},
    ]);
    await repository.block('u2');
    expect(server.sent.first.json, {'userId': 'u2'});
    expect((await repository.blockedAccounts()).single.username, 'kenny');
    await repository.unblock('u2');
    expect(server.calls, contains('DELETE /blocks/u2'));
  });

  test('following tells listeners about both profiles', () async {
    server.routes['POST /users/u2/follow'] = (_) => ok({'following': true});
    server.routes['GET /users/u2'] = (_) => ok({
      ...meJson(id: 'u2', username: 'kenny'),
      'isMe': false,
      'relationship': {'following': true, 'followedBy': false},
    });
    final updates = <String>[];
    final sub = repository.profileUpdates.listen((p) => updates.add(p.id));
    final them = await repository.follow('u2');
    await Future<void>.delayed(Duration.zero);
    expect(them.isFollowedByMe, isTrue);
    expect(updates, ['u2', 'u1']);
    await sub.cancel();
  });

  test('programme codes round-trip', () {
    for (final label in Universities.alu.programmes) {
      expect(programmeLabel(programmeCode(label)), label);
    }
  });
}
