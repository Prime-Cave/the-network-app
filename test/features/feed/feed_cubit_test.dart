import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feed/presentation/feed_cubit.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_comment.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/posts/presentation/post_list_cubit.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockProfileRepository profiles;

  /// The whole seeded feed: your people (you, Kenny, Shola via a club),
  /// then Maria and Kennys.
  const everything = ['p_1', 'p_3', 'p_2', 'p_4', 'p_6', 'p_5'];

  FeedCubit createCubit({int pageSize = 20, PostRepository? repository}) {
    final cubit = FeedCubit(
      postRepository:
          repository ?? MockPostRepository(backend, pageSize: pageSize),
      profileRepository: profiles,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  List<String> idsOf(PostsCubit cubit) =>
      cubit.state.posts.map((post) => post.id).toList();

  setUp(() {
    backend = createBackend(now: DateTime(2026, 11, 11, 12));
    profiles = MockProfileRepository(backend);
  });

  group('load', () {
    test('shows your people, the divider, then everyone else', () async {
      final cubit = createCubit();

      await cubit.load();

      expect(cubit.state.status, PostListStatus.loaded);
      expect(idsOf(cubit), everything);
      expect(cubit.state.caughtUpIndex, 4);
      expect(cubit.state.hasMore, isFalse);
    });

    test('a first page that stops before the divider has none', () async {
      final cubit = createCubit(pageSize: 2);

      await cubit.load();

      expect(idsOf(cubit), ['p_1', 'p_3']);
      expect(cubit.state.caughtUpIndex, isNull);
      expect(cubit.state.hasMore, isTrue);
    });

    test('reports a failure when offline', () async {
      backend.offline = true;
      final cubit = createCubit();

      await cubit.load();

      expect(cubit.state.status, PostListStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });

    test('offline on refresh keeps the posts and says Offline', () async {
      final cubit = createCubit();
      await cubit.load();
      backend.offline = true;

      await cubit.load();

      expect(cubit.state.status, PostListStatus.loaded);
      expect(idsOf(cubit), everything);
      expect(cubit.state.offline, isTrue);

      backend.offline = false;
      await cubit.load();
      expect(cubit.state.offline, isFalse);
    });

    test('a refresh starts again from the first page', () async {
      final cubit = createCubit(pageSize: 2);
      await cubit.load();
      await cubit.loadMore();
      expect(idsOf(cubit), hasLength(4));

      await cubit.load();

      expect(idsOf(cubit), ['p_1', 'p_3']);
      expect(cubit.state.hasMore, isTrue);
    });
  });

  group('loadMore', () {
    test('appends pages, placing the divider where More starts', () async {
      final cubit = createCubit(pageSize: 3);
      await cubit.load();
      expect(cubit.state.caughtUpIndex, isNull);

      await cubit.loadMore();
      expect(idsOf(cubit), everything);
      expect(cubit.state.caughtUpIndex, 4);
      expect(cubit.state.hasMore, isFalse);
    });

    test('does nothing once the feed is complete', () async {
      final cubit = createCubit();
      await cubit.load();
      final before = cubit.state;

      await cubit.loadMore();

      expect(cubit.state, before);
    });

    test('does nothing before the first page has loaded', () async {
      final cubit = createCubit(pageSize: 2);

      await cubit.loadMore();

      expect(cubit.state.status, PostListStatus.initial);
    });

    test('asks for one page at a time, however often it is called', () async {
      final cubit = createCubit(pageSize: 1);
      await cubit.load();

      await Future.wait([cubit.loadMore(), cubit.loadMore()]);

      expect(idsOf(cubit), ['p_1', 'p_3']);
    });

    test('shows the failure, keeps the posts, and can retry', () async {
      final cubit = createCubit(pageSize: 2);
      await cubit.load();
      backend.offline = true;

      await cubit.loadMore();

      expect(idsOf(cubit), ['p_1', 'p_3']);
      expect(cubit.state.loadMoreFailure, isA<NetworkFailure>());
      expect(cubit.state.hasMore, isTrue);

      backend.offline = false;
      await cubit.loadMore();

      expect(idsOf(cubit), ['p_1', 'p_3', 'p_2', 'p_4']);
      expect(cubit.state.loadMoreFailure, isNull);
    });

    test('a page that arrives after a refresh is dropped', () async {
      final slow = _SlowFirstMorePage(MockPostRepository(backend, pageSize: 2));
      final cubit = createCubit(repository: slow);
      await cubit.load();

      final more = cubit.loadMore();
      await cubit.load();
      slow.release();
      await more;

      expect(idsOf(cubit), ['p_1', 'p_3']);
      expect(cubit.state.isLoadingMore, isFalse);
    });
  });

  group('following', () {
    test('following someone moves their posts above the divider', () async {
      final cubit = createCubit();
      await cubit.load();

      await profiles.follow('u_maria');
      await settle();

      expect(idsOf(cubit).take(5), contains('p_6'));
      expect(cubit.state.caughtUpIndex, 5);
    });

    test('unfollowing someone moves their posts below it', () async {
      // Kenny shares a club with you, so Maria is the one to try.
      await profiles.follow('u_maria');
      final cubit = createCubit();
      await cubit.load();
      expect(cubit.state.caughtUpIndex, 5);

      await profiles.unfollow('u_maria');
      await settle();

      expect(idsOf(cubit), everything);
      expect(cubit.state.caughtUpIndex, 4);
    });
  });

  test('a new post refreshes the feed', () async {
    final posts = MockPostRepository(backend);
    final cubit = createCubit(repository: posts);
    await cubit.load();

    final created = await posts.createPost(const NewPost(text: 'Hello'));
    await settle();

    expect(idsOf(cubit).first, created.post.id);
  });

  test('likes from the feed are shared with other lists', () async {
    final posts = MockPostRepository(backend);
    final feed = createCubit(repository: posts);
    final kennysPosts = PostListCubit(
      postRepository: posts,
      userId: 'u_kenny',
      tab: ProfilePostTab.posts,
      viewerId: demoUserId,
    );
    addTearDown(kennysPosts.close);
    await feed.load();
    await kennysPosts.load();
    final p3 = feed.state.posts.firstWhere((post) => post.id == 'p_3');
    expect(p3.liked, isTrue);

    await feed.toggleLike('p_3');
    await settle();

    expect(kennysPosts.state.posts.single.liked, isFalse);
    expect(backend.requirePost('p_3').likedBy, isNot(contains(demoUserId)));
  });
}

/// Holds back the first next-page request until [release] is called.
class _SlowFirstMorePage implements PostRepository {
  _SlowFirstMorePage(this._inner);

  final PostRepository _inner;
  final Completer<void> _gate = Completer<void>();
  bool _heldOnce = false;

  void release() => _gate.complete();

  @override
  Future<FeedPage> getFeed({String? cursor}) async {
    if (cursor != null && !_heldOnce) {
      _heldOnce = true;
      await _gate.future;
    }
    return _inner.getFeed(cursor: cursor);
  }

  @override
  Stream<Post> get postUpdates => _inner.postUpdates;

  @override
  Stream<void> get listChanges => _inner.listChanges;

  @override
  Future<PostPage> getUserPosts(
    String userId, {
    ProfilePostTab tab = ProfilePostTab.posts,
    String? cursor,
  }) => _inner.getUserPosts(userId, tab: tab, cursor: cursor);

  @override
  Future<Post> getPost(String postId) => _inner.getPost(postId);

  @override
  Future<List<PostIntent>> getIntents() => _inner.getIntents();

  @override
  Future<CreatedPost> createPost(NewPost post) => _inner.createPost(post);

  @override
  Future<void> deletePost(String postId) => _inner.deletePost(postId);

  @override
  Future<LikeState> setLiked(String postId, {required bool liked}) =>
      _inner.setLiked(postId, liked: liked);

  @override
  Future<void> setHidden(String postId, {required bool hidden}) =>
      _inner.setHidden(postId, hidden: hidden);

  @override
  Future<ShareResult> share(String postId, ShareRequest request) =>
      _inner.share(postId, request);

  @override
  Future<GoingState> setGoing(String eventId, {required bool going}) =>
      _inner.setGoing(eventId, going: going);

  @override
  Future<List<PostEvent>> upcomingEvents() => _inner.upcomingEvents();

  @override
  Future<CommentPage> getComments(String postId, {String? cursor}) =>
      _inner.getComments(postId, cursor: cursor);

  @override
  Future<PostComment> addComment(String postId, String text) =>
      _inner.addComment(postId, text);

  @override
  Future<void> deleteComment(String postId, String commentId) =>
      _inner.deleteComment(postId, commentId);

  @override
  Future<void> setCommentsOff(String postId, {required bool off}) =>
      _inner.setCommentsOff(postId, off: off);
}
