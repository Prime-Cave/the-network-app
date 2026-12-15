import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/clubs/data/mock_club_repository.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockClubRepository clubs;

  setUp(() {
    backend = createBackend();
    clubs = MockClubRepository(backend);
  });

  group('listing', () {
    test('lists every club alphabetically with where Hita stands', () async {
      final list = await clubs.getClubs();

      expect(
        [for (final c in list) c.name],
        [
          'Coding Club',
          'Debate Society',
          'Founders Circle',
          'Photography Club',
        ],
      );
      final byId = {for (final c in list) c.id: c};
      expect(byId['cl_coding']!.membership, ClubMembership.member);
      expect(byId['cl_photo']!.membership, ClubMembership.admin);
      expect(byId['cl_founders']!.membership, ClubMembership.none);
      // Only admins hear about waiting students.
      expect(byId['cl_photo']!.pendingRequestCount, 1);
      expect(byId['cl_founders']!.pendingRequestCount, 0);
    });

    test('"My clubs" lists only clubs Hita is in', () async {
      final list = await clubs.getClubs(scope: ClubScope.mine);

      expect([for (final c in list) c.id], ['cl_coding', 'cl_photo']);
    });

    test('searches names and categories', () async {
      expect(
        [for (final c in await clubs.getClubs(query: 'debate')) c.id],
        ['cl_debate'],
      );
      expect(
        [for (final c in await clubs.getClubs(query: 'arts')) c.id],
        ['cl_photo'],
      );
    });

    test('fails when offline', () async {
      backend.offline = true;
      expect(clubs.getClubs(), throwsA(isA<NetworkFailure>()));
    });
  });

  group('joining', () {
    test('joining a public club makes Hita a member straight away', () async {
      final club = await clubs.join('cl_debate');

      expect(club.membership, ClubMembership.member);
      expect(club.memberCount, 3);
      expect(club.conversationId, isNotNull);
    });

    test('a private club takes a request instead', () async {
      final club = await clubs.join('cl_founders');

      expect(club.membership, ClubMembership.requested);
      expect(club.memberCount, 2);
      expect(club.conversationId, isNull);
      expect(
        clubs.getAnnouncements('cl_founders'),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('a request can be withdrawn', () async {
      await clubs.join('cl_founders');
      final club = await clubs.leave('cl_founders');

      expect(club.membership, ClubMembership.none);
    });

    test('a member can leave', () async {
      final club = await clubs.leave('cl_coding');

      expect(club.membership, ClubMembership.none);
      expect(club.memberCount, 2);
    });

    test("the only admin can't leave", () async {
      expect(clubs.leave('cl_photo'), throwsA(isA<ValidationFailure>()));
    });

    test('an unknown club is not found', () async {
      expect(clubs.join('nope'), throwsA(isA<NotFoundFailure>()));
    });
  });

  group('admins', () {
    test('see requests and can approve them', () async {
      final requests = await clubs.getJoinRequests('cl_photo');
      expect([for (final r in requests) r.user.id], ['u_maria']);

      final club = await clubs.approveRequest('cl_photo', 'u_maria');

      expect(club.memberCount, 3);
      expect(club.pendingRequestCount, 0);
      expect(backend.clubs.isMember('cl_photo', 'u_maria'), isTrue);
    });

    test('can decline a request', () async {
      final club = await clubs.declineRequest('cl_photo', 'u_maria');

      expect(club.memberCount, 2);
      expect(club.pendingRequestCount, 0);
      expect(backend.clubs.isMember('cl_photo', 'u_maria'), isFalse);
    });

    test('post announcements; members cannot', () async {
      final posted = await clubs.postAnnouncement(
        'cl_photo',
        title: '  Exhibition  ',
        content: 'Send three photos.',
      );
      expect(posted.title, 'Exhibition');
      expect((await clubs.getAnnouncements('cl_photo')).first.id, posted.id);

      expect(
        clubs.postAnnouncement('cl_coding', title: 'Hi', content: 'Hi'),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        clubs.getJoinRequests('cl_coding'),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('announcements need a title and content', () async {
      expect(
        clubs.postAnnouncement('cl_photo', title: ' ', content: 'Hi'),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        clubs.postAnnouncement('cl_photo', title: 'Hi', content: ''),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  group('starting a club', () {
    const draft = ClubDraft(
      name: 'Chess Club',
      category: 'Games & Hobbies',
      description: 'Blitz on Fridays.',
      privacy: ClubPrivacy.private,
    );

    test('makes Hita its admin and announces it', () async {
      final announced = expectLater(
        clubs.clubUpdates,
        emits(isA<Club>().having((c) => c.name, 'name', 'Chess Club')),
      );

      final club = await clubs.createClub(draft);

      expect(club.membership, ClubMembership.admin);
      expect(club.memberCount, 1);
      expect(club.isPrivate, isTrue);
      await announced;
    });

    test('gives the club a group chat in Hita\'s list', () async {
      final club = await clubs.createClub(draft);
      final chat = MockChatRepository(backend);

      final conversations = await chat.getConversations();
      final group = conversations.firstWhere(
        (c) => c.id == club.conversationId,
      );
      expect(group.title, 'Chess Club');
      expect(group.groupKind, GroupKind.club);
      expect(group.memberCount, 1);
    });

    test('rejects a taken name, ignoring case', () async {
      expect(
        clubs.createClub(draft.copyWith(name: 'coding club')),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('rejects an incomplete draft', () async {
      expect(
        clubs.createClub(const ClubDraft(name: 'X')),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  group('club group chats', () {
    test('joining a club adds its group and tells the chat list', () async {
      final chat = MockChatRepository(backend);
      final changed = expectLater(chat.groupMembershipChanges, emits(null));

      await clubs.join('cl_debate');

      await changed;
      final ids = [for (final c in await chat.getConversations()) c.id];
      expect(ids, contains('k_cl_debate'));
    });

    test('leaving a club removes its group', () async {
      final chat = MockChatRepository(backend);
      await clubs.leave('cl_coding');

      final ids = [for (final c in await chat.getConversations()) c.id];
      expect(ids, isNot(contains('k_cl_coding')));
      expect(chat.getMessages('k_cl_coding'), throwsA(isA<NotFoundFailure>()));
    });

    test('another student joining does not reload Hita\'s list', () async {
      final chat = MockChatRepository(backend);
      var changes = 0;
      final subscription = chat.groupMembershipChanges.listen((_) => changes++);
      addTearDown(subscription.cancel);

      await clubs.approveRequest('cl_photo', 'u_maria');
      await settle();

      expect(changes, 0);
    });
  });
}
