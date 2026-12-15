import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/posts/data/live_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';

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

Map<String, Object?> postJson(
  String id, {
  bool liked = false,
  int likeCount = 2,
  String status = 'published',
  Map<String, Object?>? event,
}) => {
  'id': id,
  'author': summary('u2'),
  'text': 'Hello #world',
  'intent': {'id': 'asking', 'label': 'Asking'},
  'photo': {
    'url': 'https://cdn.test/p.webp',
    'thumbUrl': 'https://cdn.test/t.webp',
    'width': 1600,
    'height': 1200,
    'alt': 'A poster for debate night',
  },
  'event': event,
  'likeCount': likeCount,
  'liked': liked,
  'mine': false,
  'status': status,
  'createdAt': '2026-11-12T10:00:00.000Z',
};

void main() {
  late FakeServer server;
  late LivePostRepository posts;

  setUp(() {
    server = FakeServer();
    posts = LivePostRepository(server.signedIn().api);
  });

  test('sends the photo description with the photo', () async {
    server.routes['POST /posts'] = (_) =>
        ok({'post': postJson('p9'), 'status': 'published', 'reason': null});

    await posts.createPost(
      const NewPost(text: 'Look', mediaId: 'm1', mediaAlt: ' Two students '),
    );
    await posts.createPost(
      const NewPost(text: 'Blank', mediaId: 'm2', mediaAlt: '  '),
    );

    expect(server.sent.first.json, {
      'text': 'Look',
      'mediaId': 'm1',
      'mediaAlt': 'Two students',
    });
    expect(server.sent.last.json, {'text': 'Blank', 'mediaId': 'm2'});
  });

  test('reads a feed page with the caught-up index', () async {
    server.routes['GET /feed'] = (r) => ok({
      'items': [postJson('a'), postJson('b', status: 'held')],
      'nextCursor': 'next',
      'caughtUpIndex': 1,
    });

    final page = await posts.getFeed(cursor: 'abc');

    expect(server.sent.single.query, {'cursor': 'abc'});
    expect(page.items.map((p) => p.id), ['a', 'b']);
    expect(page.caughtUpIndex, 1);
    expect(page.nextCursor, 'next');
    final a = page.items.first;
    expect(a.intent, const PostIntent(id: 'asking', label: 'Asking'));
    expect(a.photo?.thumbUrl, 'https://cdn.test/t.webp');
    expect(a.photo?.alt, 'A poster for debate night');
    expect(a.author.id, 'u2');
    expect(page.items.last.isHeld, isTrue);
  });

  test('asks for a profile tab', () async {
    server.routes['GET /users/u2/posts'] = (_) => ok({'items': <Object>[]});

    await posts.getUserPosts('u2', tab: ProfilePostTab.media);

    expect(server.sent.single.query, {'tab': 'media'});
  });

  test('creates a post with an event', () async {
    server.routes['POST /posts'] = (_) => ok({
      'post': postJson(
        'new',
        event: {
          'id': 'e1',
          'title': 'Debate night',
          'startsAt': '2026-11-14T17:00:00.000Z',
          'place': 'Hall A',
          'goingCount': 1,
          'going': true,
        },
      ),
      'status': 'published',
      'reason': null,
    });
    var changes = 0;
    final sub = posts.listChanges.listen((_) => changes++);
    addTearDown(sub.cancel);

    final created = await posts.createPost(
      NewPost(
        text: ' Who is coming? ',
        intentId: 'going_to',
        event: NewEvent(
          title: 'Debate night',
          startsAt: DateTime.utc(2026, 11, 14, 17),
          place: 'Hall A',
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(server.sent.single.json, {
      'text': 'Who is coming?',
      'intentId': 'going_to',
      'event': {
        'title': 'Debate night',
        'startsAt': '2026-11-14T17:00:00.000Z',
        'place': 'Hall A',
      },
    });
    expect(created.post.event?.going, isTrue);
    expect(changes, 1);
  });

  test('a like reaches every list showing the post', () async {
    server.routes['GET /feed'] = (_) => ok({
      'items': [postJson('a')],
    });
    server.routes['POST /posts/a/like'] = (_) =>
        ok({'liked': true, 'likeCount': 3});
    await posts.getFeed();
    final updates = <Post>[];
    final sub = posts.postUpdates.listen(updates.add);
    addTearDown(sub.cancel);

    final state = await posts.setLiked('a', liked: true);
    await Future<void>.delayed(Duration.zero);

    expect(state, const LikeState(liked: true, likeCount: 3));
    expect(updates.single.liked, isTrue);
    expect(updates.single.likeCount, 3);
  });

  test('unlike, hide and Undo use the right verbs', () async {
    server.routes['DELETE /posts/a/like'] = (_) =>
        ok({'liked': false, 'likeCount': 0});
    server.routes['POST /posts/a/hide'] = (_) => ok({'hidden': true});
    server.routes['DELETE /posts/a/hide'] = (_) => ok({'hidden': false});

    await posts.setLiked('a', liked: false);
    await posts.setHidden('a', hidden: true);
    await posts.setHidden('a', hidden: false);

    expect(server.calls, [
      'DELETE /posts/a/like',
      'POST /posts/a/hide',
      'DELETE /posts/a/hide',
    ]);
  });

  test('share sends the key and reports each failure', () async {
    server.routes['POST /posts/a/share'] = (_) => ok({
      'sent': [
        {'conversationId': 'c1', 'messageId': 'm1'},
        {'conversationId': 'c2', 'messageId': 'm2'},
      ],
      'failed': [
        {'target': 'u9', 'code': 'not_found', 'message': 'Not available.'},
      ],
    });

    final result = await posts.share(
      'a',
      const ShareRequest(
        key: 'key-12345678',
        conversationIds: ['c1'],
        userIds: ['u8', 'u9'],
        note: ' Look ',
      ),
    );

    expect(server.sent.single.json, {
      'key': 'key-12345678',
      'conversationIds': ['c1'],
      'userIds': ['u8', 'u9'],
      'note': 'Look',
    });
    expect(result.sentCount, 2);
    expect(
      result.failed.single,
      const ShareFailure(target: 'u9', message: 'Not available.'),
    );
  });

  test('Going updates the event on posts already shown', () async {
    server.routes['GET /feed'] = (_) => ok({
      'items': [
        postJson(
          'a',
          event: {
            'id': 'e1',
            'title': 'T',
            'startsAt': '2026-11-14T17:00:00.000Z',
            'place': 'P',
            'goingCount': 1,
            'going': false,
          },
        ),
      ],
    });
    server.routes['POST /events/e1/rsvp'] = (_) =>
        ok({'going': true, 'goingCount': 2});
    await posts.getFeed();
    final updates = <Post>[];
    final sub = posts.postUpdates.listen(updates.add);
    addTearDown(sub.cancel);

    await posts.setGoing('e1', going: true);
    await Future<void>.delayed(Duration.zero);

    expect(updates.single.event?.goingCount, 2);
    expect(updates.single.event?.going, isTrue);
  });

  test('a restricted student sees the server reason', () async {
    server.routes['POST /posts'] = (_) =>
        failWith(403, 'You can post again on Monday.', code: 'restricted');

    await expectLater(
      posts.createPost(const NewPost(text: 'Hi')),
      throwsA(isA<Failure>()),
    );
  });

  test('reads the intent tags', () async {
    server.routes['GET /intents'] = (_) => ok([
      {
        'id': 'looking_for',
        'label': 'Looking for',
        'lead': 'Looking for…',
        'placeholder': 'A designer',
      },
    ]);

    final intents = await posts.getIntents();

    expect(intents.single.lead, 'Looking for…');
    expect(intents.single.takesEvent, isFalse);
  });
}
