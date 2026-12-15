import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/data/mock_club_repository.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';
import 'package:the_network_app/features/clubs/presentation/add_club_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/club_detail_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/clubs_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockClubRepository repository;

  setUp(() {
    backend = createBackend();
    repository = MockClubRepository(backend);
  });

  group('ClubsCubit', () {
    late ClubsCubit cubit;

    setUp(() {
      cubit = ClubsCubit(repository, debounce: Duration.zero);
      addTearDown(cubit.close);
    });

    List<String> ids() => [for (final c in cubit.state.clubs) c.id];

    test('loads every club', () async {
      expect(cubit.state.status, ClubsStatus.loading);
      await cubit.load();
      expect(cubit.state.status, ClubsStatus.loaded);
      expect(ids(), hasLength(4));
    });

    test('switches to "My clubs"', () async {
      await cubit.load();
      await cubit.scopeChanged(ClubScope.mine);
      expect(ids(), ['cl_coding', 'cl_photo']);
    });

    test('searches after typing stops', () async {
      await cubit.load();
      cubit.queryChanged('found');
      expect(cubit.state.status, ClubsStatus.loading);
      await settle();
      expect(ids(), ['cl_founders']);
    });

    test('shows a failure when offline, then recovers on retry', () async {
      backend.offline = true;
      await cubit.load();
      expect(cubit.state.status, ClubsStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());

      backend.offline = false;
      await cubit.load();
      expect(cubit.state.status, ClubsStatus.loaded);
    });

    test('a failed refresh keeps the list and reports it', () async {
      await cubit.load();
      backend.offline = true;
      await cubit.load();

      expect(cubit.state.status, ClubsStatus.loaded);
      expect(ids(), hasLength(4));
      expect(cubit.state.refreshFailure, isA<NetworkFailure>());
    });

    test('a new club appears in place', () async {
      await cubit.load();
      await repository.createClub(
        const ClubDraft(
          name: 'Art Society',
          category: 'Arts & Culture',
          description: 'Drawing nights.',
        ),
      );
      await settle();
      expect(cubit.state.clubs.first.name, 'Art Society');
    });

    test('leaving a club takes it off "My clubs"', () async {
      await cubit.scopeChanged(ClubScope.mine);
      await repository.leave('cl_coding');
      await settle();
      expect(ids(), ['cl_photo']);
    });
  });

  group('ClubDetailCubit', () {
    ClubDetailCubit open(String clubId) {
      final cubit = ClubDetailCubit(repository: repository, clubId: clubId);
      addTearDown(cubit.close);
      return cubit;
    }

    test('a member sees announcements but no requests', () async {
      final cubit = open('cl_coding');
      await cubit.load();

      expect(cubit.state.status, ClubDetailStatus.loaded);
      expect(cubit.state.announcements, hasLength(2));
      expect(cubit.state.requests, isEmpty);
    });

    test('an admin also sees who is waiting', () async {
      final cubit = open('cl_photo');
      await cubit.load();

      expect([for (final r in cubit.state.requests) r.user.id], ['u_maria']);
    });

    test('an outsider of a private club sees no announcements', () async {
      final cubit = open('cl_founders');
      await cubit.load();

      expect(cubit.state.club!.canSeeAnnouncements, isFalse);
      expect(cubit.state.announcements, isEmpty);
    });

    test('an unknown club fails to load', () async {
      final cubit = open('nope');
      await cubit.load();
      expect(cubit.state.status, ClubDetailStatus.failure);
      expect(cubit.state.failure, isA<NotFoundFailure>());
    });

    test('a failed refresh keeps the page', () async {
      final cubit = open('cl_coding');
      await cubit.load();
      backend.offline = true;
      await cubit.load();

      expect(cubit.state.status, ClubDetailStatus.loaded);
      expect(cubit.state.club, isNotNull);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });

    test(
      'joining a public club shows at once and loads announcements',
      () async {
        final cubit = open('cl_debate');
        await cubit.load();
        final states = <ClubDetailState>[];
        final subscription = cubit.stream.listen(states.add);
        addTearDown(subscription.cancel);

        await cubit.join();

        expect(states.first.club!.membership, ClubMembership.member);
        expect(cubit.state.club!.membership, ClubMembership.member);
        expect(cubit.state.club!.memberCount, 3);
        expect(cubit.state.club!.conversationId, isNotNull);
      },
    );

    test('asking to join a private club shows "requested"', () async {
      final cubit = open('cl_founders');
      await cubit.load();
      await cubit.join();

      expect(cubit.state.club!.membership, ClubMembership.requested);
      expect(cubit.state.announcements, isEmpty);
    });

    test('a failed join is undone and reported', () async {
      final cubit = open('cl_debate');
      await cubit.load();
      final before = cubit.state.club;
      backend.offline = true;
      final states = <ClubDetailState>[];
      final subscription = cubit.stream.listen(states.add);
      addTearDown(subscription.cancel);

      await cubit.join();

      expect(states.first.club!.membership, ClubMembership.member);
      expect(cubit.state.club, before);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test('a failed leave is undone and keeps announcements', () async {
      final cubit = open('cl_coding');
      await cubit.load();
      final announcements = cubit.state.announcements;
      backend.offline = true;

      await cubit.leave();

      expect(cubit.state.club!.membership, ClubMembership.member);
      expect(cubit.state.announcements, announcements);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test("the only admin's leave is refused and undone", () async {
      final cubit = open('cl_photo');
      await cubit.load();

      await cubit.leave();

      expect(cubit.state.club!.membership, ClubMembership.admin);
      expect(cubit.state.requests, hasLength(1));
      expect(cubit.state.actionFailure, isA<ValidationFailure>());
    });

    test('approving lets the student in', () async {
      final cubit = open('cl_photo');
      await cubit.load();

      await cubit.approve('u_maria');

      expect(cubit.state.requests, isEmpty);
      expect(cubit.state.club!.memberCount, 3);
      expect(cubit.state.club!.pendingRequestCount, 0);
    });

    test('a failed approval puts the request back', () async {
      final cubit = open('cl_photo');
      await cubit.load();
      backend.offline = true;

      await cubit.decline('u_maria');

      expect(cubit.state.requests, hasLength(1));
      expect(cubit.state.club!.pendingRequestCount, 1);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test('posting an announcement puts it first', () async {
      final cubit = open('cl_photo');
      await cubit.load();

      final posted = await cubit.postAnnouncement(
        title: 'Exhibition',
        content: 'Send three photos.',
      );

      expect(posted, isTrue);
      expect(cubit.state.announcements.first.title, 'Exhibition');
      expect(cubit.state.isPosting, isFalse);
    });

    test('an empty announcement is not sent', () async {
      final cubit = open('cl_photo');
      await cubit.load();

      final posted = await cubit.postAnnouncement(title: '', content: 'x');

      expect(posted, isFalse);
      expect(cubit.state.actionFailure, isA<ValidationFailure>());
      expect(cubit.state.announcements, hasLength(1));
    });

    test('a failed announcement keeps the list and reports it', () async {
      final cubit = open('cl_photo');
      await cubit.load();
      backend.offline = true;

      final posted = await cubit.postAnnouncement(title: 'A', content: 'B');

      expect(posted, isFalse);
      expect(cubit.state.isPosting, isFalse);
      expect(cubit.state.announcements, hasLength(1));
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test('follows changes made elsewhere', () async {
      final cubit = open('cl_photo');
      await cubit.load();

      await repository.approveRequest('cl_photo', 'u_maria');
      await settle();

      expect(cubit.state.club!.memberCount, 3);
    });
  });

  group('AddClubCubit', () {
    late AddClubCubit cubit;

    setUp(() {
      cubit = AddClubCubit(repository);
      addTearDown(cubit.close);
    });

    const valid = ClubDraft(
      name: 'Chess Club',
      category: 'Games & Hobbies',
      description: 'Blitz on Fridays.',
    );

    test('shows what is missing and does not save', () async {
      await cubit.submit();

      expect(cubit.state.status, AddClubStatus.editing);
      expect(
        cubit.state.errors.keys,
        containsAll([
          ClubField.name,
          ClubField.category,
          ClubField.description,
        ]),
      );
    });

    test('clears errors as fields are fixed', () async {
      await cubit.submit();
      cubit.draftChanged(const ClubDraft(name: 'Chess Club'));

      expect(cubit.state.errors.containsKey(ClubField.name), isFalse);
      expect(cubit.state.errors.containsKey(ClubField.category), isTrue);
    });

    test('saves a valid club', () async {
      cubit.draftChanged(valid);
      await cubit.submit();

      expect(cubit.state.status, AddClubStatus.saved);
      expect(cubit.state.created!.membership, ClubMembership.admin);
    });

    test('reports a taken name', () async {
      cubit.draftChanged(valid.copyWith(name: 'Debate Society'));
      await cubit.submit();

      expect(cubit.state.status, AddClubStatus.failure);
      expect(cubit.state.failure, isA<ValidationFailure>());
    });

    test('reports being offline', () async {
      cubit.draftChanged(valid);
      backend.offline = true;
      await cubit.submit();

      expect(cubit.state.status, AddClubStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());
      expect(cubit.state.draft, valid);
    });
  });
}
