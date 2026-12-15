import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/presentation/edit_profile_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late EditProfileCubit cubit;

  // The demo profile is seeded with these two links.
  const seededLinks = [
    'https://example.com/hita',
    'https://example.com/hita/portfolio',
  ];

  setUp(() {
    backend = createBackend();
    cubit = EditProfileCubit(
      profileRepository: MockProfileRepository(backend),
      profile: backend.profileFor(demoUserId),
      debounce: Duration.zero,
    );
    addTearDown(cubit.close);
  });

  group('username', () {
    test('starts as the current username, ready to save', () {
      expect(cubit.state.username, 'hita_poppa');
      expect(cubit.state.usernameStatus, UsernameStatus.unchanged);
      expect(cubit.state.isUsernameReady, isTrue);
    });

    test('flags rule-breaking usernames without a lookup', () {
      cubit.usernameChanged('ab');

      expect(cubit.state.usernameStatus, UsernameStatus.invalid);
      expect(cubit.state.usernameMessage, isNotNull);
      expect(cubit.state.isUsernameReady, isFalse);
    });

    test('treats an emptied field as invalid', () {
      cubit.usernameChanged('');

      expect(cubit.state.usernameStatus, UsernameStatus.invalid);
    });

    test('lower-cases what is typed', () {
      cubit.usernameChanged('New.Name');

      expect(cubit.state.username, 'new.name');
    });

    test('reports a username someone else has', () async {
      cubit.usernameChanged('kenny_larry');
      expect(cubit.state.usernameStatus, UsernameStatus.checking);
      expect(cubit.state.isUsernameReady, isFalse);

      await settle();

      expect(cubit.state.usernameStatus, UsernameStatus.taken);
      expect(cubit.state.isUsernameReady, isFalse);
    });

    test('reports an available username', () async {
      cubit.usernameChanged('new.name');
      await settle();

      expect(cubit.state.usernameStatus, UsernameStatus.available);
      expect(cubit.state.isUsernameReady, isTrue);
    });

    test('only the latest edit counts', () async {
      cubit.usernameChanged('kenny_larry');
      cubit.usernameChanged('new.name');
      await settle();

      expect(cubit.state.username, 'new.name');
      expect(cubit.state.usernameStatus, UsernameStatus.available);
    });

    test('typing the original username back needs no lookup', () async {
      cubit.usernameChanged('new.name');
      await settle();

      cubit.usernameChanged('hita_poppa');

      expect(cubit.state.usernameStatus, UsernameStatus.unchanged);
    });

    test('surfaces a failed lookup and recovers on retry', () async {
      backend.offline = true;
      cubit.usernameChanged('new.name');
      await settle();
      expect(cubit.state.usernameStatus, UsernameStatus.error);

      backend.offline = false;
      cubit.retryUsernameCheck();
      await settle();

      expect(cubit.state.usernameStatus, UsernameStatus.available);
    });
  });

  group('links', () {
    test('start from the profile', () {
      expect(cubit.state.links, seededLinks);
    });

    test('are normalised when added', () {
      expect(cubit.addLink('example.org/me'), isTrue);

      expect(cubit.state.links.last, 'https://example.org/me');
      expect(cubit.state.linkError, isNull);
    });

    test('reject text that is not a link', () {
      expect(cubit.addLink('not a link'), isFalse);

      expect(cubit.state.links, seededLinks);
      expect(cubit.state.linkError, isNotNull);
    });

    test('reject duplicates', () {
      expect(cubit.addLink(seededLinks.first), isFalse);

      expect(cubit.state.links, seededLinks);
      expect(cubit.state.linkError, 'You already added that link.');
    });

    test('stop at the maximum', () {
      for (var i = seededLinks.length; i < AppConfig.maxProfileLinks; i++) {
        expect(cubit.addLink('example.org/$i'), isTrue);
      }
      expect(cubit.state.canAddLink, isFalse);

      expect(cubit.addLink('example.org/one-too-many'), isFalse);
      expect(cubit.state.links, hasLength(AppConfig.maxProfileLinks));
    });

    test('are removed by position', () {
      cubit.removeLinkAt(0);

      expect(cubit.state.links, [seededLinks.last]);
    });

    test('ignore an out-of-range removal', () {
      cubit.removeLinkAt(99);

      expect(cubit.state.links, seededLinks);
    });
  });

  group('save', () {
    test('writes trimmed values to the profile', () async {
      await cubit.save(firstName: '  Hita ', lastName: 'P', bio: ' New bio ');

      final saved = backend.users[demoUserId]!;
      expect(cubit.state.status, EditProfileStatus.saved);
      expect(saved.firstName, 'Hita');
      expect(saved.lastName, 'P');
      expect(saved.bio, 'New bio');
      expect(saved.links, seededLinks);
    });

    test('includes a link that was typed but not yet added', () async {
      // Regression: the old screen silently dropped the first link field.
      await cubit.save(
        firstName: 'Hita',
        lastName: 'Poppa',
        bio: '',
        pendingLink: 'example.org/new',
      );

      expect(
        backend.users[demoUserId]!.links,
        contains('https://example.org/new'),
      );
    });

    test('does not save while the typed link is invalid', () async {
      await cubit.save(
        firstName: 'Changed',
        lastName: 'Poppa',
        bio: '',
        pendingLink: 'not a link',
      );

      expect(cubit.state.status, EditProfileStatus.editing);
      expect(cubit.state.linkError, isNotNull);
      expect(backend.users[demoUserId]!.firstName, 'Hita');
    });

    test('changes the username and records the change', () async {
      final before = backend.users[demoUserId]!;
      cubit.usernameChanged('new.name');
      await settle();

      await cubit.save(firstName: 'Hita', lastName: 'Poppa', bio: '');

      final saved = backend.users[demoUserId]!;
      expect(cubit.state.status, EditProfileStatus.saved);
      expect(saved.username, 'new.name');
      expect(saved.usernameChangeCount, before.usernameChangeCount + 1);
      expect(saved.lastUsernameChangeAt, isNot(before.lastUsernameChangeAt));
    });

    test('leaves the change history alone when the username is kept', () async {
      final before = backend.users[demoUserId]!;

      await cubit.save(firstName: 'Hita', lastName: 'Poppa', bio: '');

      final saved = backend.users[demoUserId]!;
      expect(saved.username, before.username);
      expect(saved.usernameChangeCount, before.usernameChangeCount);
      expect(saved.lastUsernameChangeAt, before.lastUsernameChangeAt);
    });

    test('does not save while the username is taken', () async {
      cubit.usernameChanged('kenny_larry');
      await settle();

      await cubit.save(firstName: 'Changed', lastName: 'Poppa', bio: '');

      expect(cubit.state.status, EditProfileStatus.editing);
      expect(backend.users[demoUserId]!.firstName, 'Hita');
      expect(backend.users[demoUserId]!.username, 'hita_poppa');
    });

    test('reports the failure and changes nothing when offline', () async {
      backend.offline = true;

      await cubit.save(firstName: 'Changed', lastName: 'Poppa', bio: '');

      expect(cubit.state.status, EditProfileStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());
      expect(backend.users[demoUserId]!.firstName, 'Hita');
    });
  });

  group('intake and country', () {
    test('start as the profile\'s own', () {
      expect(cubit.state.intake, '2026-01');
      expect(cubit.state.countryCode, 'NG');
    });

    test('offers the university\'s intakes, newest first', () {
      final options = cubit.intakeOptions;

      expect(options, isNotEmpty);
      expect(options.first.compareTo(options.last), greaterThan(0));
      expect(options.map((intake) => intake.month).toSet(), {1, 5, 9});
    });

    test('saves a new intake and country', () async {
      cubit.intakeChanged('2025-09');
      cubit.countryChanged('KE');

      await cubit.save(firstName: 'Hita', lastName: 'Poppa', bio: '');

      final saved = backend.users[demoUserId]!;
      expect(cubit.state.status, EditProfileStatus.saved);
      expect(saved.intake, '2025-09');
      expect(saved.countryCode, 'KE');
      expect(backend.profileFor(demoUserId).countryCode, 'KE');
    });

    test('keeps the intake when the university stays the same', () {
      cubit.universityChanged(cubit.state.universityId);

      expect(cubit.state.intake, '2026-01');
    });

    test('keeps the old values when the save fails offline', () async {
      cubit.countryChanged('GH');
      backend.offline = true;

      await cubit.save(firstName: 'Hita', lastName: 'Poppa', bio: '');

      expect(cubit.state.status, EditProfileStatus.failure);
      expect(cubit.state.countryCode, 'GH');
      expect(backend.users[demoUserId]!.countryCode, 'NG');
    });
  });
}
