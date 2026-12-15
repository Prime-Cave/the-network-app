import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/data/live_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';

import '../../fake_server.dart';

Map<String, Object?> summary(String id) => {
  'id': id,
  'username': 'user_$id',
  'name': 'User $id',
  'image': null,
  'profileColor': 3,
  'programme': 'BSE',
  'year': 1,
};

Map<String, Object?> row(
  String id, {
  String type = 'dm',
  bool favourite = false,
  bool archived = false,
  bool mentioned = false,
  String updatedAt = '2026-11-12T10:00:00.000Z',
}) => {
  'id': id,
  'type': type,
  'tab': 'chats',
  'title': type == 'dm' ? 'User u2' : 'BSE · Jan 2025',
  'user': type == 'dm' ? summary('u2') : null,
  'group': type == 'group'
      ? {
          'id': 'grp-1',
          'kind': 'intake',
          'colour': 5,
          'memberCount': 40,
          'avatar': null,
        }
      : null,
  'lastMessage': {
    'id': 'm1',
    'type': 'text',
    'createdAt': updatedAt,
    'mine': false,
    'preview': 'Grace: notes are in',
  },
  'unread': true,
  'mentioned': mentioned,
  'favourite': favourite,
  'archived': archived,
  'muted': false,
  'requestSent': false,
  'streak': type == 'dm' ? {'weeks': 4, 'status': 'active'} : null,
  'updatedAt': updatedAt,
};

void main() {
  late FakeServer server;
  late LiveChatRepository chat;

  setUp(() {
    server = FakeServer();
    chat = LiveChatRepository(server.signedIn().api, currentUserId: () => 'me');
  });

  test('reads every tab and merges them, newest first', () async {
    server.routes['GET /conversations'] = (r) => ok({
      'items': switch (r.query['tab']) {
        'favourites' => [row('c-fav', favourite: true)],
        'chats' => [row('c-dm', updatedAt: '2026-11-12T12:00:00.000Z')],
        'groups' => [row('c-grp', type: 'group')],
        _ => <Object>[],
      },
      'nextCursor': null,
    });

    final list = await chat.getConversations();

    expect([for (final c in list) c.id], ['c-dm', 'c-fav', 'c-grp']);
    final group = list.last;
    expect(group.isGroup, isTrue);
    expect(group.groupKind, GroupKind.intake);
    expect(group.memberCount, 40);
    expect(group.tab, ChatTab.groups);
    expect(list.first.streak, const ChatStreak(weeks: 4));
    expect(list.first.preview, 'Grace: notes are in');
    expect(list[1].tab, ChatTab.favourites);
  });

  test('follows the cursor for long tabs', () async {
    server.routes['GET /conversations'] = (r) {
      if (r.query['tab'] != 'chats') return ok({'items': <Object>[]});
      return r.query['cursor'] == null
          ? ok({
              'items': [row('a')],
              'nextCursor': 'next',
            })
          : ok({
              'items': [row('b')],
              'nextCursor': null,
            });
    };

    final list = await chat.getConversations();

    expect([for (final c in list) c.id], containsAll(['a', 'b']));
  });

  test('opens a DM, then fetches it for the header', () async {
    server.routes['POST /conversations/dm'] = (_) =>
        ok({'conversationId': 'c-new', 'created': true});
    server.routes['GET /conversations/c-new'] = (_) => ok(row('c-new'));

    final c = await chat.openDirectConversation('u2');

    expect(c.id, 'c-new');
    expect(server.sent.first.json, {'userId': 'u2'});
  });

  test('favourite, archive and mute go as a patch', () async {
    server.routes['PATCH /conversations/c1'] = (_) => ok({'id': 'c1'});
    server.routes['GET /conversations/c1'] = (_) =>
        ok(row('c1', archived: true));

    final c = await chat.updateConversation('c1', archived: true);

    expect(server.sent.first.json, {'archived': true});
    expect(c.tab, ChatTab.archived);
  });

  test('reads messages of every type, with typing and the request', () async {
    server.routes['GET /conversations/c1/messages'] = (r) => ok({
      'items': [
        {
          'id': 'm1',
          'conversationId': 'c1',
          'clientId': 'x1',
          'type': 'text',
          'mine': true,
          'sender': summary('me'),
          'text': 'Hi',
          'photo': null,
          'post': null,
          'deleted': false,
          'createdAt': '2026-11-12T10:00:00.000Z',
        },
        {
          'id': 'm2',
          'conversationId': 'c1',
          'type': 'photo',
          'mine': false,
          'sender': summary('u2'),
          'text': null,
          'photo': {
            'url': 'https://cdn.test/p.webp',
            'thumbUrl': 't',
            'alt': 'The whiteboard after class',
          },
          'post': null,
          'deleted': false,
          'createdAt': '2026-11-12T10:01:00.000Z',
        },
        {
          'id': 'm3',
          'conversationId': 'c1',
          'type': 'post_share',
          'mine': false,
          'sender': summary('u2'),
          'text': null,
          'photo': null,
          'post': {'id': 'p1', 'unavailable': true},
          'deleted': false,
          'createdAt': '2026-11-12T10:02:00.000Z',
        },
        {
          'id': 'm4',
          'conversationId': 'c1',
          'type': 'system',
          'mine': false,
          'sender': null,
          'text': streakStartedText,
          'deleted': false,
          'createdAt': '2026-11-12T10:03:00.000Z',
        },
      ],
      'nextCursor': 'm1',
      'typing': ['u2'],
      'request': {'id': 'r1', 'fromMe': false},
    });

    final page = await chat.getMessages('c1', afterId: 'm0');

    expect(server.sent.first.query, {'after': 'm0'});
    expect(
      [for (final m in page.messages) m.type],
      [
        MessageType.text,
        MessageType.photo,
        MessageType.postShare,
        MessageType.system,
      ],
    );
    expect(page.messages.first.isMine, isTrue);
    expect(page.messages.first.clientId, 'x1');
    expect(page.messages[1].photoUrl, 'https://cdn.test/p.webp');
    expect(page.messages[1].photoAlt, 'The whiteboard after class');
    expect(page.messages[2].post?.unavailable, isTrue);
    expect(page.messages[3].sender, isNull);
    expect(page.olderCursor, 'm1');
    expect(page.typing, ['u2']);
    expect(page.pendingRequestFromMe, isFalse);
    expect(page.pendingRequestId, 'r1');
  });

  test('sends a photo with its description', () async {
    server.routes['POST /conversations/c1/messages'] = (r) => ok({
      'id': 'm10',
      'conversationId': 'c1',
      'clientId': 'ph',
      'type': 'photo',
      'mine': true,
      'sender': summary('me'),
      'text': null,
      'photo': {'url': 'u', 'thumbUrl': 't', 'alt': 'A cat on the desk'},
      'deleted': false,
      'createdAt': '2026-11-12T10:00:00.000Z',
    });

    final sent = await chat.sendMessage(
      'c1',
      const OutgoingMessage(
        clientId: 'ph',
        type: MessageType.photo,
        mediaId: 'm1',
        mediaAlt: 'A cat on the desk ',
      ),
    );

    expect(server.sent.first.json, {
      'clientId': 'ph',
      'type': 'photo',
      'mediaId': 'm1',
      'mediaAlt': 'A cat on the desk',
    });
    expect(sent.photoAlt, 'A cat on the desk');
  });

  test('sends with the client id and type', () async {
    server.routes['POST /conversations/c1/messages'] = (r) => ok({
      'id': 'm9',
      'conversationId': 'c1',
      'clientId': 'abc',
      'type': 'post_share',
      'mine': true,
      'sender': summary('me'),
      'text': null,
      'post': {'id': 'p1', 'text': 'Hello', 'author': summary('u3')},
      'deleted': false,
      'createdAt': '2026-11-12T10:00:00.000Z',
    });

    final sent = await chat.sendMessage(
      'c1',
      const OutgoingMessage(
        clientId: 'abc',
        type: MessageType.postShare,
        postId: 'p1',
      ),
    );

    expect(server.sent.first.json, {
      'clientId': 'abc',
      'type': 'post_share',
      'postId': 'p1',
    });
    expect(sent.post?.author?.id, 'u3');
  });

  test("a request that's pending comes back with its code", () async {
    server.routes['POST /conversations/c1/messages'] = (_) => failWith(
      403,
      'You can send one message until Ada accepts.',
      code: 'request_pending',
    );

    await expectLater(
      chat.sendMessage('c1', const OutgoingMessage(clientId: 'z', text: 'Hi')),
      throwsA(
        isA<ValidationFailure>().having(
          (f) => f.code,
          'code',
          'request_pending',
        ),
      ),
    );
  });

  test('reads, accepts and deletes requests', () async {
    server.routes['GET /requests'] = (_) => ok({
      'items': [
        {
          'id': 'r1',
          'conversationId': 'c1',
          'fromIntro': true,
          'user': {...summary('u2'), 'bio': 'Hi'},
          'sharedContext': {
            'contexts': [
              {'type': 'event', 'label': 'You were both at Debate night'},
            ],
            'sharedInterests': <Object>[],
          },
          'message': {
            'type': 'text',
            'text': 'Hello!',
            'createdAt': '2026-11-12T10:00:00.000Z',
          },
          'createdAt': '2026-11-12T10:00:00.000Z',
          'expiresAt': '2026-12-12T10:00:00.000Z',
        },
      ],
    });
    server.routes['POST /requests/r1/accept'] = (_) =>
        ok({'conversationId': 'c1'});
    server.routes['POST /requests/r1/delete'] = (_) => ok({'deleted': true});

    final requests = await chat.getRequests();
    expect(requests.single.sharedContext, ['You were both at Debate night']);
    expect(requests.single.message, 'Hello!');
    expect(requests.single.fromIntro, isTrue);

    expect(await chat.acceptRequest('r1'), 'c1');
    await chat.deleteRequest('r1');
    expect(server.calls.last, 'POST /requests/r1/delete');
  });

  test('read, typing and delete hit their routes', () async {
    server.routes['POST /conversations/c1/read'] = (_) => ok({});
    server.routes['POST /conversations/c1/typing'] = (_) => ok({});
    server.routes['DELETE /conversations/c1/messages/m1'] = (_) => ok({});

    await chat.markRead('c1');
    await chat.sendTyping('c1');
    await chat.deleteMessage('c1', 'm1');

    expect(server.calls, [
      'POST /conversations/c1/read',
      'POST /conversations/c1/typing',
      'DELETE /conversations/c1/messages/m1',
    ]);
  });

  test('creates a group; a taken name keeps its code', () async {
    server.routes['POST /groups'] = (r) => (r.json! as Map)['name'] == 'Taken'
        ? failWith(
            409,
            'A group with that name already exists.',
            code: 'name_taken',
          )
        : ok({
            'id': 'g1',
            'conversationId': 'c9',
            'name': 'Night owls',
            'open': true,
            'invited': 2,
          });

    final created = await chat.createGroup(
      name: ' Night owls ',
      open: true,
      memberIds: ['u2', 'u3'],
    );
    expect(created.conversationId, 'c9');
    expect(created.invited, 2);
    expect(server.sent.first.json, {
      'name': 'Night owls',
      'open': true,
      'memberIds': ['u2', 'u3'],
    });

    await expectLater(
      chat.createGroup(name: 'Taken', open: true, memberIds: const []),
      throwsA(
        isA<ValidationFailure>().having((f) => f.code, 'code', 'name_taken'),
      ),
    );
  });
}
