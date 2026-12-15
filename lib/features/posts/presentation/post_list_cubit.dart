import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';

enum PostListStatus { initial, loading, loaded, failure }

class PostListState extends Equatable {
  const PostListState({
    this.status = PostListStatus.initial,
    this.posts = const [],
    this.failure,
    this.actionFailure,
    this.nextCursor,
    this.isLoadingMore = false,
    this.loadMoreFailure,
    this.caughtUpIndex,
    this.offline = false,
  });

  final PostListStatus status;
  final List<Post> posts;

  /// Why loading the list failed.
  final Failure? failure;

  /// A failed like, hide or Going. Shown once as a toast.
  final Failure? actionFailure;

  /// Where the next page starts. Null when the list is complete.
  final String? nextCursor;

  final bool isLoadingMore;

  /// Why the most recent next-page request failed. Shown with a retry.
  final Failure? loadMoreFailure;

  /// Where "You're caught up with your people" goes in [posts] (spec F3),
  /// or null when it isn't reached yet.
  final int? caughtUpIndex;

  /// The last refresh couldn't reach the server; [posts] are what was
  /// loaded before.
  final bool offline;

  bool get hasMore => nextCursor != null;

  PostListState copyWith({
    PostListStatus? status,
    List<Post>? posts,
    Failure? Function()? failure,
    Failure? Function()? actionFailure,
    String? Function()? nextCursor,
    bool? isLoadingMore,
    Failure? Function()? loadMoreFailure,
    int? Function()? caughtUpIndex,
    bool? offline,
  }) {
    return PostListState(
      status: status ?? this.status,
      posts: posts ?? this.posts,
      failure: failure != null ? failure() : this.failure,
      actionFailure: actionFailure != null
          ? actionFailure()
          : this.actionFailure,
      nextCursor: nextCursor != null ? nextCursor() : this.nextCursor,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreFailure: loadMoreFailure != null
          ? loadMoreFailure()
          : this.loadMoreFailure,
      caughtUpIndex: caughtUpIndex != null
          ? caughtUpIndex()
          : this.caughtUpIndex,
      offline: offline ?? this.offline,
    );
  }

  @override
  List<Object?> get props => [
    status,
    posts,
    failure,
    actionFailure,
    nextCursor,
    isLoadingMore,
    loadMoreFailure,
    caughtUpIndex,
    offline,
  ];
}

/// A post taken out of a list by "Hide this post", kept for Undo.
class HiddenPost extends Equatable {
  const HiddenPost({required this.post, required this.index});

  final Post post;
  final int index;

  @override
  List<Object?> get props => [post, index];
}

/// A list of posts with likes, hiding, Going, refresh and paging.
///
/// Subclasses say where the posts come from with [fetchPage]. Everything else
/// is shared, so a like made in the feed behaves exactly like one made on a
/// profile.
abstract class PostsCubit extends Cubit<PostListState> {
  PostsCubit(this.postRepository) : super(const PostListState()) {
    _updates = postRepository.postUpdates.listen(_onPostUpdated);
    _changes = postRepository.listChanges.listen((_) => _onListChanged());
  }

  @protected
  final PostRepository postRepository;

  late final StreamSubscription<Post> _updates;
  late final StreamSubscription<void> _changes;

  /// Posts with a like or Going in flight, to ignore double taps.
  final Set<String> _pending = {};

  /// Bumped by every [load], so a slower, older response is ignored.
  int _generation = 0;

  /// One page of posts. [cursor] is null for the first page.
  @protected
  Future<FeedPage> fetchPage(String? cursor);

  /// Called when a post that is not in the list changes elsewhere. Lists that
  /// gain posts that way (your own Likes) override this.
  @protected
  void onPostNotListed(Post post) {}

  /// Loads the first page, or refreshes it. A refresh keeps the current posts
  /// on screen until the new ones arrive.
  Future<void> load() async {
    final generation = ++_generation;
    if (state.status != PostListStatus.loaded) {
      emit(state.copyWith(status: PostListStatus.loading, failure: () => null));
    }
    try {
      final page = await fetchPage(null);
      if (isClosed || generation != _generation) return;
      emit(
        PostListState(
          status: PostListStatus.loaded,
          posts: page.items,
          nextCursor: page.nextCursor,
          caughtUpIndex: page.caughtUpIndex,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) return;
      final failure = asFailure(error);
      if (state.status == PostListStatus.loaded) {
        // A failed refresh keeps what's on screen (spec F3: "show cached
        // posts with a quiet Offline strip").
        emit(
          failure is NetworkFailure
              ? state.copyWith(offline: true)
              : state.copyWith(actionFailure: () => failure),
        );
      } else {
        emit(
          state.copyWith(
            status: PostListStatus.failure,
            failure: () => failure,
          ),
        );
      }
    }
  }

  /// Appends the next page. Does nothing while a page is already loading,
  /// when the list is complete, or before the first page has loaded.
  Future<void> loadMore() async {
    final cursor = state.nextCursor;
    if (state.status != PostListStatus.loaded ||
        cursor == null ||
        state.isLoadingMore) {
      return;
    }
    final generation = _generation;
    emit(state.copyWith(isLoadingMore: true, loadMoreFailure: () => null));
    try {
      final page = await fetchPage(cursor);
      if (isClosed || generation != _generation) return;
      final known = {for (final post in state.posts) post.id};
      final fresh = [
        for (final post in page.items)
          if (!known.contains(post.id)) post,
      ];
      final pageIndex = page.caughtUpIndex;
      int? caughtUp = state.caughtUpIndex;
      if (caughtUp == null && pageIndex != null) {
        // Count only this page's posts that were new, before the divider.
        final before = page.items
            .take(pageIndex)
            .where((p) => !known.contains(p.id))
            .length;
        caughtUp = state.posts.length + before;
      }
      emit(
        state.copyWith(
          posts: [...state.posts, ...fresh],
          nextCursor: () => page.nextCursor,
          isLoadingMore: false,
          caughtUpIndex: () => caughtUp,
          offline: false,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          isLoadingMore: false,
          loadMoreFailure: () => asFailure(error),
        ),
      );
    }
  }

  /// Like or unlike straight away, then settle on what the server says.
  Future<void> toggleLike(String postId) async {
    final original = _find(postId);
    if (original == null || !_pending.add(postId)) return;
    final liked = !original.liked;
    final count = original.likeCount + (liked ? 1 : -1);
    _replace(
      original.copyWith(liked: liked, likeCount: count < 0 ? 0 : count),
      actionFailure: () => null,
    );
    try {
      final confirmed = await postRepository.setLiked(postId, liked: liked);
      final current = _find(postId);
      if (!isClosed && current != null) {
        _replace(
          current.copyWith(
            liked: confirmed.liked,
            likeCount: confirmed.likeCount,
          ),
        );
      }
    } catch (error) {
      final current = _find(postId);
      if (!isClosed && current != null) {
        _replace(
          current.copyWith(
            liked: original.liked,
            likeCount: original.likeCount,
          ),
          actionFailure: () => asFailure(error),
        );
      }
    } finally {
      _pending.remove(postId);
    }
  }

  /// Going on an event post, straight away, then settled by the server.
  Future<void> toggleGoing(String postId) async {
    final original = _find(postId);
    final event = original?.event;
    if (original == null || event == null || !_pending.add(postId)) return;
    final going = !event.going;
    final count = event.goingCount + (going ? 1 : -1);
    _replace(
      original.copyWith(
        event: event.copyWith(going: going, goingCount: count < 0 ? 0 : count),
      ),
      actionFailure: () => null,
    );
    try {
      final confirmed = await postRepository.setGoing(event.id, going: going);
      final current = _find(postId);
      if (!isClosed && current != null) {
        _replace(
          current.copyWith(
            event: event.copyWith(
              going: confirmed.going,
              goingCount: confirmed.goingCount,
            ),
          ),
        );
      }
    } catch (error) {
      if (!isClosed && _find(postId) != null) {
        _replace(original, actionFailure: () => asFailure(error));
      }
    } finally {
      _pending.remove(postId);
    }
  }

  /// "Hide this post": gone at once; returns what Undo needs, or null if
  /// the post isn't here.
  Future<HiddenPost?> hide(String postId) async {
    final index = state.posts.indexWhere((p) => p.id == postId);
    if (index < 0) return null;
    final hidden = HiddenPost(post: state.posts[index], index: index);
    _removeAt(index);
    try {
      await postRepository.setHidden(postId, hidden: true);
      return hidden;
    } catch (error) {
      if (!isClosed) {
        _insert(hidden);
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
      return null;
    }
  }

  /// Puts a hidden post back where it was.
  Future<void> undoHide(HiddenPost hidden) async {
    if (state.posts.any((p) => p.id == hidden.post.id)) return;
    _insert(hidden);
    try {
      await postRepository.setHidden(hidden.post.id, hidden: false);
    } catch (error) {
      if (!isClosed) {
        final index = state.posts.indexWhere((p) => p.id == hidden.post.id);
        if (index >= 0) _removeAt(index);
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
    }
  }

  /// Your own post: delete it for everyone.
  Future<bool> delete(String postId) async {
    try {
      await postRepository.deletePost(postId);
      final index = state.posts.indexWhere((p) => p.id == postId);
      if (!isClosed && index >= 0) _removeAt(index);
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
      return false;
    }
  }

  /// Your own post: turns its comments off or back on. Returns true when
  /// the server took it; the repository's update refreshes the card.
  Future<bool> setCommentsOff(String postId, {required bool off}) async {
    try {
      await postRepository.setCommentsOff(postId, off: off);
      final index = state.posts.indexWhere((p) => p.id == postId);
      if (!isClosed && index >= 0) {
        final posts = [...state.posts];
        posts[index] = posts[index].copyWith(commentsOff: off);
        emit(state.copyWith(posts: posts));
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
      return false;
    }
  }

  /// Takes out every post by [userId], after a block.
  /// Takes a post out of the list after the server already hid it (a
  /// report hides the post for the reporter).
  void dropPost(String postId) {
    final index = state.posts.indexWhere((p) => p.id == postId);
    if (index >= 0) _removeAt(index);
  }

  void dropAuthor(String userId) {
    for (var i = state.posts.length - 1; i >= 0; i--) {
      if (state.posts[i].author.id == userId) _removeAt(i);
    }
  }

  void _removeAt(int index) {
    final posts = [...state.posts]..removeAt(index);
    final caughtUp = state.caughtUpIndex;
    emit(
      state.copyWith(
        posts: posts,
        caughtUpIndex: () =>
            caughtUp != null && index < caughtUp ? caughtUp - 1 : caughtUp,
      ),
    );
  }

  void _insert(HiddenPost hidden) {
    final index = hidden.index.clamp(0, state.posts.length);
    final posts = [...state.posts]..insert(index, hidden.post);
    final caughtUp = state.caughtUpIndex;
    emit(
      state.copyWith(
        posts: posts,
        caughtUpIndex: () =>
            caughtUp != null && index < caughtUp ? caughtUp + 1 : caughtUp,
      ),
    );
  }

  Post? _find(String postId) {
    for (final post in state.posts) {
      if (post.id == postId) return post;
    }
    return null;
  }

  void _replace(Post post, {Failure? Function()? actionFailure}) {
    final posts = [
      for (final existing in state.posts)
        existing.id == post.id ? post : existing,
    ];
    emit(state.copyWith(posts: posts, actionFailure: actionFailure));
  }

  /// Keeps this list in step with changes made from another tab or screen.
  void _onPostUpdated(Post post) {
    if (state.status != PostListStatus.loaded || _pending.contains(post.id)) {
      return;
    }
    if (_find(post.id) != null) {
      _replace(post);
      return;
    }
    onPostNotListed(post);
  }

  /// A new or deleted post: refresh from the top.
  void _onListChanged() {
    if (state.status == PostListStatus.loaded) unawaited(load());
  }

  @override
  Future<void> close() async {
    await _updates.cancel();
    await _changes.cancel();
    return super.close();
  }
}

/// One tab of a profile (spec F8).
class PostListCubit extends PostsCubit {
  PostListCubit({
    required PostRepository postRepository,
    required this.userId,
    required this.tab,
    required this.viewerId,
  }) : super(postRepository);

  /// Whose profile this list belongs to.
  final String userId;
  final ProfilePostTab tab;

  /// The signed-in user.
  final String viewerId;

  @override
  Future<FeedPage> fetchPage(String? cursor) async {
    final page = await postRepository.getUserPosts(
      userId,
      tab: tab,
      cursor: cursor,
    );
    return FeedPage(items: page.items, nextCursor: page.nextCursor);
  }

  /// A post the viewer has just liked elsewhere joins their own Likes tab.
  @override
  void onPostNotListed(Post post) {
    final isViewersLikes = tab == ProfilePostTab.likes && userId == viewerId;
    if (isViewersLikes && post.liked) {
      final posts = [...state.posts, post]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      emit(state.copyWith(posts: posts));
    }
  }
}
