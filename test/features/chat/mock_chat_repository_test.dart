import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';

import '../../helpers.dart';

/// A Wednesday, so the seed's "yesterday" is in the same week.
final DateTime wednesday = DateTime(2026, 11, 11, 12);

OutgoingMessage text(String body, [String clientId = '']) => OutgoingMessage(
  clientId: clientId.isEmpty ? 'c-${body.hashCode}' : clientId,
  text: body,
);

void main() {
  late MockBackend backend;
  late MockChatRepository chat;

  setUp(() {
    backend = createBackend(now: wednesday);
    chat = MockChatRepository(backend);
  });

  group('conversation list', () {
    test(
      'has the country group and started direct chats, newest first',
      () async {
        final list = await chat.getConversations();

        expect(
          [for (final c in list) c.id],
          ['c_maria', 'g_ng', 'k_cl_coding', 'k_cl_photo', 'c_kenny'],
        );
        final group = list[1];
        expect(group.kind, ConversationKind.group);
        expect(group.groupKind, GroupKind.country);
        expect(group.title, 'Nigeria');
        expect(group.groupId, 'NG');
        // Hita and Shola are both from Nigeria.
        expect(group.memberCount, 2);
      },
    );

    test('says what has not been read', () async {
      final list = await chat.getConversations();
      final unread = {for (final c in list) c.id: c.unread};

      expect(unread, {
        'c_maria': true,
        'g_ng': true,
        'k_cl_coding': true,
        'k_cl_photo': false,
        'c_kenny': false,
      });
    });

    test('names the other student in a direct chat', () async {
      final maria = (await chat.getConversations()).first;

      expect(maria.otherUser?.id, 'u_maria');
      expect(maria.title, maria.otherUser?.displayName);
      expect(maria.preview, 'Amazing, see you there 🙌');
    });

    test(
      'previews group messages with the sender and yours with You',
      () async {
        final list = await chat.getConversations();
        final byId = {for (final c in list) c.id: c};

        expect(byId['g_ng']!.preview, startsWith('Shola: '));
        expect(byId['k_cl_photo']!.preview, startsWith('You: '));
      },
    );

    test('leaves out direct chats with no messages', () async {
      await chat.openDirectConversation('u_kennys');

      final ids = [for (final c in await chat.getConversations()) c.id];

      expect(ids, isNot(contains(startsWith('c_new_'))));
    });

    test('fails when offline', () async {
      backend.offline = true;

      expect(chat.getConversations(), throwsA(isA<NetworkFailure>()));
    });
  });

  group('tabs (F10.1)', () {
    test('every conversation is in exactly one tab', () async {
      final list = await chat.getConversations();
      final tabs = {for (final c in list) c.id: c.tab};

      expect(tabs['c_kenny'], ChatTab.favourites);
      expect(tabs['c_maria'], ChatTab.chats);
      expect(tabs['g_ng'], ChatTab.groups);
    });

    test('favouriting a group moves it to Favourites and back', () async {
      var group = await chat.updateConversation('g_ng', favourite: true);
      expect(group.tab, ChatTab.favourites);

      group = await chat.updateConversation('g_ng', favourite: false);
      expect(group.tab, ChatTab.groups);
    });

    test('archiving a favourite moves it to Archived', () async {
      final kenny = await chat.updateConversation('c_kenny', archived: true);

      expect(kenny.favourite, isTrue);
      expect(kenny.tab, ChatTab.archived);
    });

    test('an archived chat stays archived when messages arrive', () async {
      await chat.updateConversation('c_maria', archived: true);
      backend.chat.addMessage(
        conversationId: 'c_maria',
        senderId: 'u_maria',
        text: 'Still on for Saturday?',
      );

      final maria = await chat.getConversation('c_maria');
      expect(maria.tab, ChatTab.archived);
    });

    test('an @mention brings an archived group back to Groups', () async {
      await chat.updateConversation('g_ng', archived: true);
      final me = backend.users[demoUserId]!;
      backend.chat.addMessage(
        conversationId: 'g_ng',
        senderId: 'u_shola',
        text: '@${me.username} are you bringing the speaker?',
      );

      var group = await chat.getConversation('g_ng');
      expect(group.mentioned, isTrue);
      expect(group.tab, ChatTab.groups);

      await chat.markRead('g_ng');
      group = await chat.getConversation('g_ng');
      expect(group.mentioned, isFalse);
      expect(group.tab, ChatTab.archived);
    });

    test('muting is saved', () async {
      final muted = await chat.updateConversation('g_ng', muted: true);
      expect(muted.muted, isTrue);
    });
  });

  group('direct conversations', () {
    test('opening one twice returns the same conversation', () async {
      final first = await chat.openDirectConversation('u_kennys');
      final second = await chat.openDirectConversation('u_kennys');

      expect(second.id, first.id);
      expect(first.otherUser?.id, 'u_kennys');
    });

    test('reuses an existing conversation', () async {
      final maria = await chat.openDirectConversation('u_maria');

      expect(maria.id, 'c_maria');
    });

    test('cannot be opened with yourself or a missing student', () async {
      expect(
        chat.openDirectConversation(demoUserId),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        chat.openDirectConversation('u_missing'),
        throwsA(isA<NotFoundFailure>()),
      );
    });

    test("other students' conversations stay private", () async {
      final other = backend.chat.directBetween('u_kenny', 'u_kennys');

      expect(chat.getMessages(other.id), throwsA(isA<NotFoundFailure>()));
    });

    test('after a block the chat leaves the list and stays closed', () async {
      backend.blocked[demoUserId] = ['u_maria'];

      final ids = [for (final c in await chat.getConversations()) c.id];
      expect(ids, isNot(contains('c_maria')));
      expect(chat.getMessages('c_maria'), throwsA(isA<NotFoundFailure>()));
    });
  });

  group('messages (F10.3)', () {
    test('come oldest first and know who wrote them', () async {
      final page = await chat.getMessages('c_maria');
      final messages = page.messages;

      expect(messages, hasLength(3));
      expect(messages.first.sender?.id, 'u_maria');
      expect(messages[1].isMine, isTrue);
      expect(messages.first.sentAt.isBefore(messages.last.sentAt), isTrue);
      expect(page.olderCursor, isNull);
    });

    test('sending stores the trimmed text and tells listeners', () async {
      final changed = chat.updates.first;

      final sent = await chat.sendMessage('c_kenny', text('  Shipped it!  '));

      expect(sent.text, 'Shipped it!');
      expect(sent.isMine, isTrue);
      await changed;
      final conversation = await chat.getConversation('c_kenny');
      expect(conversation.preview, 'You: Shipped it!');
      expect(conversation.unread, isFalse);
    });

    test('the same client id is stored once (offline retry)', () async {
      final first = await chat.sendMessage('c_kenny', text('Once', 'abc'));
      final again = await chat.sendMessage('c_kenny', text('Once', 'abc'));

      expect(again.id, first.id);
      final page = await chat.getMessages('c_kenny');
      expect(page.messages.where((m) => m.clientId == 'abc'), hasLength(1));
    });

    test('polling for news returns only newer messages', () async {
      final page = await chat.getMessages('c_maria');
      backend.chat.addMessage(
        conversationId: 'c_maria',
        senderId: 'u_maria',
        text: 'One more thing',
      );

      final news = await chat.getMessages(
        'c_maria',
        afterId: page.messages.last.id,
      );
      expect([for (final m in news.messages) m.text], ['One more thing']);
    });

    test('older messages come a page at a time', () async {
      for (var i = 0; i < AppConfig.chatPageSize + 5; i++) {
        backend.chat.addMessage(
          conversationId: 'c_kenny',
          senderId: 'u_kenny',
          text: 'n$i',
        );
      }
      final latest = await chat.getMessages('c_kenny');
      expect(latest.messages, hasLength(AppConfig.chatPageSize));
      expect(latest.olderCursor, isNotNull);

      final older = await chat.getMessages(
        'c_kenny',
        beforeCursor: latest.olderCursor,
      );
      expect(older.messages, hasLength(7));
      expect(older.olderCursor, isNull);
    });

    test('rejects empty and over-long messages', () async {
      expect(
        chat.sendMessage('c_kenny', text('   ')),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        chat.sendMessage(
          'c_kenny',
          text('a' * (AppConfig.chatMessageMaxLength + 1)),
        ),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('sends photos and shared posts', () async {
      final photo = await chat.sendMessage(
        'c_kenny',
        const OutgoingMessage(
          clientId: 'p1',
          type: MessageType.photo,
          mediaId: 'm_private_1',
        ),
      );
      final post = await chat.sendMessage(
        'c_kenny',
        const OutgoingMessage(
          clientId: 'p2',
          type: MessageType.postShare,
          postId: 'p_3',
        ),
      );

      expect(photo.type, MessageType.photo);
      expect(post.post?.id, 'p_3');
      expect(post.post?.unavailable, isFalse);
      expect(
        (await chat.getConversation('c_kenny')).preview,
        'You: Shared a post',
      );
    });

    test('deleting your own message leaves a placeholder', () async {
      final sent = await chat.sendMessage('c_kenny', text('Oops'));
      await chat.deleteMessage('c_kenny', sent.id);

      final page = await chat.getMessages('c_kenny');
      final deleted = page.messages.firstWhere((m) => m.id == sent.id);
      expect(deleted.deleted, isTrue);
      expect(deleted.text, isEmpty);
    });

    test("you can't delete someone else's message", () async {
      final page = await chat.getMessages('c_maria');

      expect(
        chat.deleteMessage('c_maria', page.messages.first.id),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('marking read clears unread', () async {
      await chat.markRead('c_maria');

      final maria = await chat.getConversation('c_maria');
      expect(maria.unread, isFalse);
    });

    test('typing shows to the others for a few seconds', () async {
      backend.chat.setTyping('c_maria', 'u_maria');

      final page = await chat.getMessages('c_maria');
      expect(page.typing, ['u_maria']);
    });
  });

  group('message requests (F10.2)', () {
    test("a request waits in Requests, not the receiver's list", () async {
      final ids = [for (final c in await chat.getConversations()) c.id];
      expect(ids, isNot(contains('c_amara')));

      final requests = await chat.getRequests();
      expect(requests.single.sender.id, 'u_amara');
      expect(requests.single.message, contains('photo walk'));
    });

    test('a first message to someone who does not follow you is a request '
        'and only one message is allowed', () async {
      final dm = await chat.openDirectConversation('u_kennys');
      await chat.sendMessage(dm.id, text('Hi Kenny!'));

      final shown = await chat.getConversation(dm.id);
      expect(shown.requestSent, isTrue);
      await expectLater(
        chat.sendMessage(dm.id, text('Hello?')),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.code,
            'code',
            'request_pending',
          ),
        ),
      );
    });

    test('accepting moves it into Chats', () async {
      final id = await chat.acceptRequest('r_amara');

      expect(id, 'c_amara');
      final ids = [for (final c in await chat.getConversations()) c.id];
      expect(ids, contains('c_amara'));
      expect(await chat.getRequests(), isEmpty);
    });

    test('deleting hides it and the sender cannot send another', () async {
      await chat.deleteRequest('r_amara');
      expect(await chat.getRequests(), isEmpty);

      backend.currentUserId = 'u_amara';
      await expectLater(
        chat.sendMessage('c_amara', text('Hello again')),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.code,
            'code',
            'request_declined',
          ),
        ),
      );
    });

    test('someone who follows you messages you straight away', () async {
      backend.currentUserId = 'u_kenny';
      backend.following['u_kenny'] = {demoUserId};
      final dm = await chat.openDirectConversation('u_kennys');
      backend.following['u_kennys'] = {'u_kenny'};

      await chat.sendMessage(dm.id, text('Hey'));

      expect((await chat.getConversation(dm.id)).requestSent, isFalse);
    });
  });

  group('streaks (F11)', () {
    test('show on DMs: active with weeks, or paused', () async {
      final list = await chat.getConversations();
      final byId = {for (final c in list) c.id: c};

      expect(byId['c_kenny']!.streak, const ChatStreak(weeks: 3));
      expect(byId['c_maria']!.streak?.paused, isTrue);
      expect(byId['g_ng']!.streak, isNull);
    });

    test(
      'start when you both message in a week, with a system message',
      () async {
        await chat.acceptRequest('r_amara');
        await chat.sendMessage('c_amara', text('Of course, join us!'));

        final shola = await chat.getConversation('c_amara');
        expect(shola.streak, const ChatStreak(weeks: 1));
        final page = await chat.getMessages('c_amara');
        final system = page.messages.where((m) => m.isSystem);
        expect(system.single.text, streakStartedText);
        expect(system.single.sender, isNull);
      },
    );

    test('are hidden when streaks are off', () async {
      backend.settings = backend.settings.copyWith(streaksOn: false);

      final kenny = await chat.getConversation('c_kenny');
      expect(kenny.streak, isNull);
    });
  });

  group('groups (F10.4, F10.5)', () {
    test('creating a group makes you a member with your invitees', () async {
      final created = await chat.createGroup(
        name: 'Night owls',
        open: true,
        memberIds: ['u_maria', 'u_missing'],
      );

      expect(created.invited, 1);
      final group = await chat.getConversation(created.conversationId);
      expect(group.title, 'Night owls');
      expect(group.memberCount, 2);
      expect(group.groupKind, GroupKind.club);
    });

    test('a closed group is custom', () async {
      final created = await chat.createGroup(
        name: 'Study pod',
        open: false,
        memberIds: const [],
      );

      final group = await chat.getConversation(created.conversationId);
      expect(group.groupKind, GroupKind.custom);
    });

    test('names are 3 to 40 characters and open names are unique', () async {
      expect(
        chat.createGroup(name: 'ab', open: true, memberIds: const []),
        throwsA(isA<ValidationFailure>()),
      );
      await chat.createGroup(name: 'Run club', open: true, memberIds: const []);
      expect(
        chat.createGroup(name: 'run CLUB', open: true, memberIds: const []),
        throwsA(
          isA<ValidationFailure>().having((f) => f.code, 'code', 'name_taken'),
        ),
      );
    });
  });

  group('country groups', () {
    test('a new student joins their country group on onboarding', () async {
      backend.currentUserId = null;
      await MockAuthRepository(
        backend,
        pickAccount: () async => 'new.kenyan@alustudent.com',
      ).signInWithGoogle();
      await MockProfileRepository(backend).completeOnboarding(
        OnboardingData(
          firstName: 'New',
          lastName: 'Kenyan',
          universityId: 'alu',
          programme: 'BSc. Software Engineering (BSE)',
          bio: '',
          interests: const ['Coding', 'Design', 'Startups'],
          skills: const [],
          intake: '2025-09',
          countryCode: 'KE',
        ),
      );

      final groups = [
        for (final c in await chat.getConversations())
          if (c.isGroup) c,
      ];

      expect(groups.single.id, 'g_ke');
      expect(groups.single.memberCount, 2);
      expect(groups.single.preview, contains('Habari'));
    });

    test('changing country moves the student to the new group', () async {
      final moved = chat.groupMembershipChanges.first;
      final me = backend.users[demoUserId]!;

      await MockProfileRepository(backend).updateProfile(
        ProfileUpdate(
          username: me.username,
          firstName: me.firstName,
          lastName: me.lastName,
          universityId: me.universityId,
          programme: me.programme,
          bio: me.bio,
          links: me.links,
          countryCode: 'GH',
        ),
      );
      await moved;

      final ids = [for (final c in await chat.getConversations()) c.id];
      expect(ids, contains('g_gh'));
      expect(ids, isNot(contains('g_ng')));
      expect(chat.getMessages('g_ng'), throwsA(isA<NotFoundFailure>()));
    });
  });
}
