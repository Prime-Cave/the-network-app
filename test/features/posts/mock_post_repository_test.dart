import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/domain/university.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockPostRepository posts;
  final now = DateTime(2026, 11, 11, 12);

  setUp(() {
    backend = createBackend(now: now);
    posts = MockPostRepository(backend);
  });

  List<String> ids(List<Post> items) => [for (final p in items) p.id];

  group('feed (F3)', () {
    test('your people first, newest first, then everyone else', () async {
      final page = await posts.getFeed();

      // You, Kenny (followed) and Shola (a club group) first; Maria and
      // Kennys after.
      expect(ids(page.items), ['p_1', 'p_3', 'p_2', 'p_4', 'p_6', 'p_5']);
      expect(page.caughtUpIndex, 4);
      expect(page.nextCursor, isNull);
    });

    test('pages through both sections with no repeats', () async {
      final small = MockPostRepository(backend, pageSize: 2);
      final seen = <String>[];
      int? caughtUp;
      String? cursor;
      do {
        final page = await small.getFeed(cursor: cursor);
        if (page.caughtUpIndex != null) {
          caughtUp = seen.length + page.caughtUpIndex!;
        }
        seen.addAll(ids(page.items));
        cursor = page.nextCursor;
      } while (cursor != null);

      expect(seen, ['p_1', 'p_3', 'p_2', 'p_4', 'p_6', 'p_5']);
      expect(caughtUp, 4);
    });

    test('people in your groups count as your people', () async {
      final group = backend.chat.createGroup(
        ownerId: demoUserId,
        name: 'Study pod',
        open: true,
        memberIds: {'u_maria'},
      );
      expect(group.kind, ConversationKind.group);

      final page = await posts.getFeed();

      expect(ids(page.items).take(5), contains('p_6'));
      expect(page.caughtUpIndex, 5);
    });

    test('never shows posts by people blocked either way', () async {
      backend.blocked[demoUserId] = ['u_kenny'];
      backend.blocked['u_shola'] = [demoUserId];

      final page = await posts.getFeed();

      expect(ids(page.items), isNot(contains('p_3')));
      expect(ids(page.items), isNot(contains('p_4')));
    });

    test('a hidden post goes, and Undo brings it back', () async {
      await posts.setHidden('p_3', hidden: true);
      expect(ids((await posts.getFeed()).items), isNot(contains('p_3')));

      await posts.setHidden('p_3', hidden: false);
      expect(ids((await posts.getFeed()).items), contains('p_3'));
    });

    test('a held post never shows in a feed; its author sees it', () async {
      backend.requirePost('p_3').status = PostStatus.held;

      expect(ids((await posts.getFeed()).items), isNot(contains('p_3')));
      await expectLater(posts.getPost('p_3'), throwsA(isA<NotFoundFailure>()));

      backend.currentUserId = 'u_kenny';
      final own = await posts.getUserPosts('u_kenny');
      expect(own.items.first.isHeld, isTrue);
      expect(ids((await posts.getFeed()).items), isNot(contains('p_3')));
    });
  });

  group('create (F4)', () {
    test('saves trimmed text with an intent, and lists change', () async {
      var changes = 0;
      final sub = posts.listChanges.listen((_) => changes++);
      addTearDown(sub.cancel);

      final created = await posts.createPost(
        const NewPost(
          text: '  A designer, 5 hours a week  ',
          intentId: 'looking_for',
        ),
      );
      await settle();

      expect(created.held, isFalse);
      expect(created.post.text, 'A designer, 5 hours a week');
      expect(created.post.intent?.label, 'Looking for');
      expect(created.post.mine, isTrue);
      expect(changes, 1);
      expect((await posts.getFeed()).items.first.id, created.post.id);
    });

    test('300 characters and no more; empty needs a photo', () async {
      await posts.createPost(NewPost(text: 'a' * 300));
      await expectLater(
        posts.createPost(NewPost(text: 'a' * 301)),
        throwsA(isA<ValidationFailure>()),
      );
      await expectLater(
        posts.createPost(const NewPost(text: '  ')),
        throwsA(isA<ValidationFailure>()),
      );
      final photoOnly = await posts.createPost(
        const NewPost(text: '', mediaId: 'm_public_1'),
      );
      expect(photoOnly.post.photo, isNotNull);
    });

    test('an unknown intent is refused', () async {
      await expectLater(
        posts.createPost(const NewPost(text: 'Hi', intentId: 'nope')),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('only Going to and Event posts carry an event', () async {
      final event = NewEvent(
        title: 'Debate night',
        startsAt: now.add(const Duration(days: 2)),
        place: 'Hall A',
      );
      await expectLater(
        posts.createPost(NewPost(text: 'Hi', intentId: 'asking', event: event)),
        throwsA(isA<ValidationFailure>()),
      );
      await expectLater(
        posts.createPost(const NewPost(text: 'Hi', intentId: 'going_to')),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('an event post makes an event the author is going to, and it '
        'shows in Find once it starts', () async {
      final created = await posts.createPost(
        NewPost(
          text: 'Come along',
          intentId: 'event',
          event: NewEvent(
            title: 'Photowalk',
            startsAt: now.subtract(const Duration(hours: 1)),
            place: 'Main gate',
          ),
        ),
      );

      final event = created.post.event!;
      expect(event.goingCount, 1);
      expect(event.going, isTrue);
      final places = await MockPeopleRepository(
        backend,
      ).places(PlaceCategory.event);
      expect(places.map((p) => p.id), contains('event:${event.id}'));
    });

    test('you can delete only your own post', () async {
      await expectLater(
        posts.deletePost('p_3'),
        throwsA(isA<NotFoundFailure>()),
      );
      await posts.deletePost('p_1');
      expect(ids((await posts.getFeed()).items), isNot(contains('p_1')));
    });
  });

  group('likes and Going (F3, F17)', () {
    test('liking twice counts once; unliking takes it back', () async {
      final before = (await posts.getPost('p_6')).likeCount;

      final liked = await posts.setLiked('p_6', liked: true);
      final again = await posts.setLiked('p_6', liked: true);
      final unliked = await posts.setLiked('p_6', liked: false);

      expect(liked, LikeState(liked: true, likeCount: before + 1));
      expect(again.likeCount, before + 1);
      expect(unliked, LikeState(liked: false, likeCount: before));
    });

    test('Going counts once and can be taken back', () async {
      final eventId = (await posts.getPost('p_3')).event!.id;
      final before = (await posts.getPost('p_3')).event!.goingCount;

      final going = await posts.setGoing(eventId, going: true);
      expect(going, GoingState(going: true, goingCount: before + 1));
      expect(
        (await posts.setGoing(eventId, going: true)).goingCount,
        before + 1,
      );
      expect((await posts.setGoing(eventId, going: false)).goingCount, before);
    });
  });

  group('share (F5)', () {
    test('to 3 people makes 3 messages, and a retry makes none', () async {
      const request = ShareRequest(
        key: 'k-123456789',
        userIds: ['u_kenny', 'u_maria', 'u_shola'],
        note: 'Look!',
      );
      int shares() => backend.chat.messages
          .where((m) => m.type == MessageType.postShare && m.postId == 'p_6')
          .length;

      final first = await posts.share('p_6', request);
      final retry = await posts.share('p_6', request);

      expect(first.sentCount, 3);
      expect(retry.sentCount, 3);
      expect(shares(), 3);
    });

    test('to someone new goes as a message request', () async {
      final stranger = backend.createUser(
        email: 'new.student@alustudent.com',
        university: Universities.alu,
        firstName: 'New',
      );
      final requestsBefore = backend.chat.requests.length;

      await posts.share(
        'p_6',
        ShareRequest(key: 'k-new-person', userIds: [stranger.id]),
      );

      expect(backend.chat.requests.length, requestsBefore + 1);
      expect(backend.chat.requests.last.toId, stranger.id);
    });

    test('one blocked person does not stop the rest', () async {
      backend.blocked['u_maria'] = [demoUserId];

      final result = await posts.share(
        'p_1',
        const ShareRequest(key: 'k-partial-1', userIds: ['u_kenny', 'u_maria']),
      );

      expect(result.sentCount, 1);
      expect(result.failed.single.target, 'u_maria');
    });
  });

  group('profile tabs (F8)', () {
    test('Media has only photo posts; Likes is yours alone', () async {
      final media = await posts.getUserPosts(
        demoUserId,
        tab: ProfilePostTab.media,
      );
      expect(ids(media.items), ['p_1']);

      final likes = await posts.getUserPosts(
        demoUserId,
        tab: ProfilePostTab.likes,
      );
      expect(ids(likes.items), containsAll(['p_3', 'p_4']));

      await expectLater(
        posts.getUserPosts('u_kenny', tab: ProfilePostTab.likes),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });
}
