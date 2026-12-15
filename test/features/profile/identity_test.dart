import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/media/data/mock_media_repository.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/presentation/edit_venture_cubit.dart';
import 'package:the_network_app/features/profile/presentation/profile_cubit.dart';

import '../../helpers.dart';

/// Phase 1 (Identity) rules on the app side, against the mock backend.
void main() {
  late MockBackend backend;
  late MockProfileRepository repository;

  setUp(() {
    backend = createBackend();
    repository = MockProfileRepository(backend);
  });

  ProfileCubit cubitFor(String userId) {
    final cubit = ProfileCubit(
      profileRepository: repository,
      userId: userId,
      isSelf: userId == demoUserId,
      mediaRepository: MockMediaRepository(backend),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  group('profile checklist (F8.3)', () {
    test('loads on your own profile only', () async {
      final mine = cubitFor(demoUserId);
      await mine.load();
      expect(mine.state.completeness, isNotNull);

      final theirs = cubitFor('u_kenny');
      await theirs.load();
      expect(theirs.state.completeness, isNull);
    });

    test(
      'ticks items as they are done, and hides for good at 5 of 5',
      () async {
        var result = await repository.getCompleteness();
        expect(result.isDone(ChecklistItem.bio), isTrue);
        expect(result.isDone(ChecklistItem.interests), isTrue);
        expect(result.isDone(ChecklistItem.photo), isFalse);
        expect(result.isDone(ChecklistItem.venture), isFalse);
        expect(result.showChecklist, isTrue);

        final cubit = cubitFor(demoUserId);
        await cubit.load();
        await cubit.changePhoto(Uint8List.fromList([1, 2, 3]));
        expect(cubit.state.profile?.photoUrl, isNotNull);
        expect(cubit.state.completeness?.isDone(ChecklistItem.photo), isTrue);

        await repository.saveVenture(
          const ProfileVenture(name: 'Kora', stage: VentureStage.building),
        );
        // Joining a club completes the last item.
        backend.clubs.clubs.first.members[demoUserId] = ClubMembership.member;
        result = await repository.getCompleteness();
        expect(result.doneCount, 5);
        expect(result.hidden, isTrue);
        expect(result.showChecklist, isFalse);

        // Taking something away later doesn't bring the checklist back.
        await repository.deleteVenture();
        result = await repository.getCompleteness();
        expect(result.doneCount, 4);
        expect(result.showChecklist, isFalse);
      },
    );
  });

  group('blocking (F13)', () {
    test('blocks: the profile closes and neither can see the other', () async {
      final cubit = cubitFor('u_kenny');
      await cubit.load();
      expect(cubit.state.profile?.isFollowedByMe, isTrue);

      await cubit.block();
      expect(cubit.state.blocked, isTrue);

      await expectLater(
        repository.getProfile('u_kenny'),
        throwsA(isA<NotFoundFailure>()),
      );
      expect(backend.isFollowing(demoUserId, 'u_kenny'), isFalse);

      backend.currentUserId = 'u_kenny';
      await expectLater(
        repository.getProfile(demoUserId),
        throwsA(isA<NotFoundFailure>()),
      );
      await expectLater(
        repository.follow(demoUserId),
        throwsA(isA<NotFoundFailure>()),
      );
    });

    test(
      'blocked people leave the onboarding tray, and unblock works',
      () async {
        expect(
          (await repository.previewByInterests(['Debate'])).map((u) => u.id),
          contains('u_kenny'),
        );
        await repository.block('u_kenny');
        expect(
          (await repository.previewByInterests(['Debate'])).map((u) => u.id),
          isNot(contains('u_kenny')),
        );
        expect((await repository.blockedAccounts()).single.id, 'u_kenny');

        await repository.unblock('u_kenny');
        expect(await repository.blockedAccounts(), isEmpty);
        expect((await repository.getProfile('u_kenny')).id, 'u_kenny');
      },
    );

    test("you can't block yourself", () async {
      await expectLater(
        repository.block(demoUserId),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  group('shared context (F8.1)', () {
    test(
      'shows a true reason on someone else’s profile, none on yours',
      () async {
        final maria = await repository.getProfile('u_maria');
        expect(
          maria.sharedContext,
          contains("You're both in the January 2026 intake"),
        );
        final kenny = await repository.getProfile('u_kenny');
        expect(kenny.sharedContext, isEmpty);
        final me = await repository.getProfile(demoUserId);
        expect(me.sharedContext, isEmpty);
      },
    );
  });

  group('venture (F18)', () {
    test('the editor saves a valid venture and refuses a bad one', () async {
      final cubit = EditVentureCubit(profileRepository: repository);
      addTearDown(cubit.close);
      expect(cubit.state.problem, 'Give your venture a name.');

      cubit.edit(name: 'Kora', url: 'ftp://kora');
      expect(cubit.state.problem, startsWith('Use a full link'));

      cubit.edit(url: 'https://kora.app', stage: VentureStage.pilot);
      expect(cubit.state.problem, isNull);
      await cubit.save();
      expect(cubit.state.status, EditVentureStatus.saved);

      final me = await repository.getProfile(demoUserId);
      expect(me.venture?.name, 'Kora');
      expect(me.venture?.stage, VentureStage.pilot);
    });

    test('limits the name to 40 and the one-liner to 80 characters', () {
      expect(
        ProfileVenture(name: 'x' * 41, stage: VentureStage.idea).problem,
        isNotNull,
      );
      expect(
        ProfileVenture(
          name: 'Kora',
          oneLiner: 'x' * 81,
          stage: VentureStage.idea,
        ).problem,
        isNotNull,
      );
    });
  });

  group('interests (F2)', () {
    test('need at least 3', () async {
      await expectLater(
        repository.setInterests(['Coding', 'Design']),
        throwsA(isA<ValidationFailure>()),
      );
      final me = await repository.setInterests(['Coding', 'Design', 'Film']);
      expect(me.interests, ['Coding', 'Design', 'Film']);
    });
  });
}
