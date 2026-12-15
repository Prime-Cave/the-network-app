import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feed/presentation/feed_cubit.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/presentation/post_list_cubit.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockPostRepository posts;

  PostListCubit tab(String userId, ProfilePostTab tab) {
    final cubit = PostListCubit(
      postRepository: posts,
      userId: userId,
      tab: tab,
      viewerId: demoUserId,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  FeedCubit feed() {
    final cubit = FeedCubit(
      postRepository: posts,
      profileRepository: MockProfileRepository(backend),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  Post postIn(PostsCubit cubit, String id) =>
      cubit.state.posts.firstWhere((post) => post.id == id);

  List<String> ids(PostsCubit cubit) => [
    for (final p in cubit.state.posts) p.id,
  ];

  setUp(() {
    backend = createBackend(now: DateTime(2026, 11, 11, 12));
    posts = MockPostRepository(backend);
  });

  group('profile tabs', () {
    test('Posts lists what they wrote, newest first', () async {
      final cubit = tab(demoUserId, ProfilePostTab.posts);
      await cubit.load();
      expect(ids(cubit), ['p_1', 'p_2']);
    });

    test('Media lists only posts with a photo', () async {
      final cubit = tab(demoUserId, ProfilePostTab.media);
      await cubit.load();
      expect(ids(cubit), ['p_1']);
    });

    test('a post you like elsewhere joins your Likes', () async {
      final likes = tab(demoUserId, ProfilePostTab.likes);
      await likes.load();
      expect(ids(likes), isNot(contains('p_6')));

      final home = feed();
      await home.load();
      await home.toggleLike('p_6');
      await settle();

      expect(ids(likes), contains('p_6'));
    });

    test('reports a failure when offline', () async {
      backend.offline = true;
      final cubit = tab(demoUserId, ProfilePostTab.posts);
      await cubit.load();
      expect(cubit.state.status, PostListStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });
  });

  group('like (F3: instant, then reconciled)', () {
    test('the heart and count change at once, then match the server', () async {
      final cubit = feed();
      await cubit.load();
      final before = postIn(cubit, 'p_6');

      final pending = cubit.toggleLike('p_6');
      expect(postIn(cubit, 'p_6').liked, isTrue);
      expect(postIn(cubit, 'p_6').likeCount, before.likeCount + 1);
      await pending;

      expect(postIn(cubit, 'p_6').liked, isTrue);
      expect(backend.requirePost('p_6').likedBy, contains(demoUserId));
    });

    test('rolls back and says why when offline', () async {
      final cubit = feed();
      await cubit.load();
      final before = postIn(cubit, 'p_6');
      backend.offline = true;

      await cubit.toggleLike('p_6');

      expect(postIn(cubit, 'p_6'), before);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test('a second tap while the first is in flight is ignored', () async {
      final cubit = feed();
      await cubit.load();

      await Future.wait([cubit.toggleLike('p_6'), cubit.toggleLike('p_6')]);

      expect(postIn(cubit, 'p_6').liked, isTrue);
    });
  });

  group('hide (F3: gone with an Undo toast)', () {
    test(
      'the post goes, the divider moves up, and Undo restores both',
      () async {
        final cubit = feed();
        await cubit.load();
        expect(cubit.state.caughtUpIndex, 4);

        final hidden = await cubit.hide('p_3');

        expect(ids(cubit), isNot(contains('p_3')));
        expect(cubit.state.caughtUpIndex, 3);
        expect(backend.requirePost('p_3').hiddenBy, contains(demoUserId));

        await cubit.undoHide(hidden!);

        expect(ids(cubit)[1], 'p_3');
        expect(cubit.state.caughtUpIndex, 4);
        expect(backend.requirePost('p_3').hiddenBy, isEmpty);
      },
    );

    test('a failed hide puts the post back', () async {
      final cubit = feed();
      await cubit.load();
      backend.offline = true;

      final hidden = await cubit.hide('p_3');

      expect(hidden, isNull);
      expect(ids(cubit), contains('p_3'));
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });
  });

  group('Going (F17)', () {
    test('counts at once and is saved', () async {
      final cubit = feed();
      await cubit.load();
      final before = postIn(cubit, 'p_3').event!;

      await cubit.toggleGoing('p_3');

      final after = postIn(cubit, 'p_3').event!;
      expect(after.going, !before.going);
      expect(after.goingCount, before.goingCount + (before.going ? -1 : 1));
      expect(
        backend.events.require(before.id).attendeeIds.contains(demoUserId),
        after.going,
      );
    });

    test('rolls back when offline', () async {
      final cubit = feed();
      await cubit.load();
      final before = postIn(cubit, 'p_3');
      backend.offline = true;

      await cubit.toggleGoing('p_3');

      expect(postIn(cubit, 'p_3'), before);
    });
  });

  test('deleting your own post takes it out', () async {
    final cubit = feed();
    await cubit.load();

    expect(await cubit.delete('p_1'), isTrue);
    await settle();

    expect(ids(cubit), isNot(contains('p_1')));
  });

  test('blocking an author takes out all their posts', () async {
    final cubit = feed();
    await cubit.load();

    cubit.dropAuthor('u_kenny');

    expect(ids(cubit), isNot(contains('p_3')));
    expect(cubit.state.caughtUpIndex, 3);
  });
}
