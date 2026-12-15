import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/presentation/chat_thread_cubit.dart';
import 'package:the_network_app/features/media/data/mock_media_repository.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockChatRepository repository;
  var ids = 0;

  ChatThreadCubit open({
    String? conversationId,
    String? withUserId,
    Duration? pollInterval,
    SharedPost? replyTo,
  }) {
    final cubit = ChatThreadCubit(
      repository: repository,
      media: MockMediaRepository(backend),
      profiles: MockProfileRepository(backend),
      me: backend.users[demoUserId]!.toSummary(),
      conversationId: conversationId,
      withUserId: withUserId,
      newClientId: () => 'client-${++ids}',
      pollInterval: pollInterval,
      replyTo: replyTo,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  List<String> texts(ChatThreadCubit cubit) => [
    for (final message in cubit.state.messages) message.text,
  ];

  setUp(() {
    backend = createBackend(now: DateTime(2026, 11, 11, 12));
    repository = MockChatRepository(backend);
  });

  group('opening', () {
    test('loads the messages and marks them read', () async {
      final cubit = open(conversationId: 'c_maria');
      expect(cubit.state.status, ChatThreadStatus.loading);

      await cubit.load();
      await settle();

      expect(cubit.state.status, ChatThreadStatus.loaded);
      expect(cubit.state.conversation?.title, isNotEmpty);
      expect(cubit.state.messages, hasLength(3));
      final maria = await repository.getConversation('c_maria');
      expect(maria.unread, isFalse);
    });

    test('"Message" on a profile starts the direct conversation, with the '
        'first-conversation card', () async {
      final cubit = open(withUserId: 'u_kennys');

      await cubit.load();
      await settle();

      expect(cubit.state.status, ChatThreadStatus.loaded);
      expect(cubit.state.conversation?.otherUser?.id, 'u_kennys');
      expect(cubit.state.messages, isEmpty);
      final first = cubit.state.firstContext;
      expect(first, isNotNull);
      expect(first!.arrivesAsRequest, isTrue);
    });

    test('shows a failure when offline, then recovers on retry', () async {
      final cubit = open(conversationId: 'c_maria');
      backend.offline = true;

      await cubit.load();
      expect(cubit.state.status, ChatThreadStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());

      backend.offline = false;
      await cubit.load();
      expect(cubit.state.status, ChatThreadStatus.loaded);
    });

    test('a conversation you are not in cannot be opened', () async {
      final other = backend.chat.directBetween('u_kenny', 'u_kennys');
      final cubit = open(conversationId: other.id);

      await cubit.load();

      expect(cubit.state.status, ChatThreadStatus.failure);
      expect(cubit.state.failure, isA<NotFoundFailure>());
    });
  });

  group('sending', () {
    test('shows the message at once, then confirms it', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();

      final sending = cubit.send('  Shipped!  ');
      expect(cubit.state.messages.last.text, 'Shipped!');
      expect(cubit.state.messages.last.delivery, MessageDelivery.sending);

      await sending;
      expect(cubit.state.messages.last.delivery, MessageDelivery.sent);
      expect(cubit.state.messages.last.id, startsWith('m_new_'));
      expect(texts(cubit).where((text) => text == 'Shipped!'), hasLength(1));
    });

    test('ignores an empty message', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();

      await cubit.send('   ');

      expect(cubit.state.messages, hasLength(2));
    });

    test('a failed send keeps the message, marked as not sent', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();
      backend.offline = true;

      await cubit.send('Are you there?');

      final failed = cubit.state.messages.last;
      expect(failed.text, 'Are you there?');
      expect(failed.delivery, MessageDelivery.failed);
      expect(cubit.state.sendFailure, isA<NetworkFailure>());
      expect(backend.chat.messagesIn('c_kenny'), hasLength(2));
    });

    test('a failed message can be sent again', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();
      backend.offline = true;
      await cubit.send('Are you there?');
      backend.offline = false;

      await cubit.retry(cubit.state.messages.last.id);

      expect(cubit.state.messages.last.delivery, MessageDelivery.sent);
      expect(backend.chat.messagesIn('c_kenny'), hasLength(3));
    });

    test('a message sent offline goes on reconnect, exactly once '
        '(F10 AC)', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();
      backend.offline = true;
      await cubit.send('Queued');
      expect(cubit.state.messages.last.delivery, MessageDelivery.failed);

      backend.offline = false;
      await cubit.refresh();
      await cubit.refresh();
      await settle();

      expect(cubit.state.messages.last.delivery, MessageDelivery.sent);
      expect(texts(cubit).where((t) => t == 'Queued'), hasLength(1));
      expect(
        backend.chat.messagesIn('c_kenny').where((m) => m.text == 'Queued'),
        hasLength(1),
      );
    });

    test(
      'a retry after the server already stored it is not a duplicate',
      () async {
        final cubit = open(conversationId: 'c_kenny');
        await cubit.load();
        // The server stored it but the answer was lost.
        backend.chat.addMessage(
          conversationId: 'c_kenny',
          senderId: demoUserId,
          text: 'Lost answer',
          clientId: 'client-1',
        );
        await repository.sendMessage(
          'c_kenny',
          const OutgoingMessage(clientId: 'client-1', text: 'Lost answer'),
        );

        expect(
          backend.chat
              .messagesIn('c_kenny')
              .where((m) => m.clientId == 'client-1'),
          hasLength(1),
        );
      },
    );

    test('a failed message can be deleted', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();
      backend.offline = true;
      await cubit.send('Are you there?');

      cubit.discard(cubit.state.messages.last.id);

      expect(texts(cubit), isNot(contains('Are you there?')));
    });

    test('only failed messages can be retried or deleted', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();
      final sentId = cubit.state.messages.last.id;

      cubit.discard(sentId);
      await cubit.retry(sentId);

      expect(cubit.state.messages, hasLength(2));
    });

    test('sends a photo, uploaded privately', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();

      await cubit.sendPhoto(Uint8List.fromList([1, 2, 3]));

      final last = cubit.state.messages.last;
      expect(last.type, MessageType.photo);
      expect(last.delivery, MessageDelivery.sent);
      expect(last.photoAlt, isNull);
    });

    test('keeps the photo description, trimmed (WCAG 1.1.1)', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();

      await cubit.sendPhoto(
        Uint8List.fromList([1, 2, 3]),
        alt: '  Our   stand at the fair ',
      );

      expect(cubit.state.messages.last.photoAlt, 'Our stand at the fair');
    });

    test('deleting your message shows it as deleted', () async {
      final cubit = open(conversationId: 'c_kenny');
      await cubit.load();
      await cubit.send('Oops');
      final id = cubit.state.messages.last.id;

      await cubit.deleteMessage(id);

      expect(cubit.state.messages.last.deleted, isTrue);
    });
  });

  group('requests', () {
    test('a first message to someone new allows one message', () async {
      final cubit = open(withUserId: 'u_kennys');
      await cubit.load();

      await cubit.send('Hi!');
      await settle();

      expect(cubit.state.waitingForThem, isTrue);
      expect(cubit.state.conversation?.requestSent, isTrue);
    });

    test('a request to you waits for Accept, then opens', () async {
      final cubit = open(conversationId: 'c_amara');
      await cubit.load();

      expect(cubit.state.awaitingMyAnswer, isTrue);
      await cubit.acceptRequest();

      expect(cubit.state.awaitingMyAnswer, isFalse);
      expect(await repository.getRequests(), isEmpty);
    });

    test('deleting the request closes the chat', () async {
      final cubit = open(conversationId: 'c_amara');
      await cubit.load();

      await cubit.deleteRequest();

      expect(cubit.state.requestHandled, isTrue);
    });
  });

  group('live updates', () {
    test("adds others' new messages and marks them read", () async {
      final cubit = open(conversationId: 'c_maria');
      await cubit.load();

      backend.chat.addMessage(
        conversationId: 'c_maria',
        senderId: 'u_maria',
        text: 'Bring snacks!',
      );
      await settle();

      expect(texts(cubit).last, 'Bring snacks!');
      final maria = await repository.getConversation('c_maria');
      expect(maria.unread, isFalse);
    });

    test('ignores messages in other conversations', () async {
      final cubit = open(conversationId: 'c_maria');
      await cubit.load();

      backend.chat.addMessage(
        conversationId: 'c_kenny',
        senderId: 'u_kenny',
        text: 'Elsewhere',
      );
      await settle();

      expect(texts(cubit), isNot(contains('Elsewhere')));
    });

    test('group messages show their sender', () async {
      final cubit = open(conversationId: 'g_ng');
      await cubit.load();

      backend.chat.addMessage(
        conversationId: 'g_ng',
        senderId: 'u_shola',
        text: 'Bringing the speakers',
      );
      await settle();

      expect(cubit.state.messages.last.sender?.id, 'u_shola');
      expect(cubit.state.conversation?.isGroup, isTrue);
    });

    test('shows who is typing', () async {
      final cubit = open(conversationId: 'c_maria');
      await cubit.load();

      backend.chat.setTyping('c_maria', 'u_maria');
      await settle();

      expect(cubit.state.typing, ['u_maria']);
    });

    test('typing tells the others', () async {
      final cubit = open(conversationId: 'c_maria');
      await cubit.load();

      await cubit.typing();
      await cubit.typing();

      // Only Hita typed; others see it, she doesn't.
      expect(backend.chat.typingIn('c_maria', 'u_maria'), [demoUserId]);
    });

    test('a streak starting shows its system message', () async {
      final cubit = open(conversationId: 'c_amara');
      await cubit.load();
      await cubit.acceptRequest();

      await cubit.send('Yes, join us!');
      await settle();

      expect(
        cubit.state.messages.where((m) => m.isSystem).single.text,
        streakStartedText,
      );
    });
  });

  group('reply to a post (F3: replies go to chat)', () {
    test('the first message carries the quoted post, once', () async {
      final cubit = open(
        withUserId: 'u_kenny',
        replyTo: const SharedPost(id: 'p_3', text: 'Hackathon kickoff'),
      );
      await cubit.load();
      expect(cubit.state.quote?.id, 'p_3');

      await cubit.send('Count me in');
      await cubit.send('See you there');

      final mine = cubit.state.messages.where((m) => m.isMine).toList();
      final reply = mine[mine.length - 2];
      expect(reply.type, MessageType.postShare);
      expect(reply.text, 'Count me in');
      expect(reply.post?.id, 'p_3');
      expect(mine.last.type, MessageType.text);
      expect(cubit.state.quote, isNull);
    });

    test('the quote can be dropped before sending', () async {
      final cubit = open(
        withUserId: 'u_kenny',
        replyTo: const SharedPost(id: 'p_3'),
      );
      await cubit.load();

      cubit.clearQuote();
      await cubit.send('Hi');

      expect(cubit.state.messages.last.type, MessageType.text);
    });
  });
}
