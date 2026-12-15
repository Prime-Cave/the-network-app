import 'dart:async';

import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_chat_store.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_comment.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

/// In-memory [PostRepository], following the same rules as the server.
class MockPostRepository implements PostRepository {
  MockPostRepository(this._backend, {this.pageSize = AppConfig.feedPageSize});

  final MockBackend _backend;

  /// Posts per feed page; tests make it small.
  final int pageSize;
  final StreamController<void> _listChanges =
      StreamController<void>.broadcast();
  int _created = 0;

  MockChatStore get _chat => _backend.chat;

  @override
  Stream<Post> get postUpdates => _backend.postUpdates;

  @override
  Stream<void> get listChanges => _listChanges.stream;

  /// You, people you follow, and people in your groups.
  Set<String> _peopleOf(String me) {
    final people = <String>{me, ...?_backend.following[me]};
    for (final record in _chat.listFor(me)) {
      if (record.kind != ConversationKind.group) continue;
      for (final userId in _backend.users.keys) {
        if (_chat.isMember(record, userId)) people.add(userId);
      }
    }
    return people;
  }

  bool _visible(PostRecord record, String me) {
    if (record.status != PostStatus.published) return false;
    if (record.hiddenBy.contains(me)) return false;
    if (_backend.safety.isMuted(me, record.authorId)) return false;
    return !_backend.isBlockedEitherWay(me, record.authorId);
  }

  @override
  Future<FeedPage> getFeed({String? cursor}) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final people = _peopleOf(me);
    final visible = _backend.posts.where((r) => _visible(r, me));
    final mine = visible.where((r) => people.contains(r.authorId)).toList()
      ..sort(_newestFirst);
    final more = visible.where((r) => !people.contains(r.authorId)).toList()
      ..sort(_newestFirst);
    final all = [...mine, ...more];
    final start = cursor == null ? 0 : int.tryParse(cursor);
    if (start == null || start < 0) {
      throw const ValidationFailure('That cursor is not valid.');
    }
    final end = (start + pageSize).clamp(0, all.length);
    final page = start >= all.length ? <PostRecord>[] : all.sublist(start, end);
    final caughtUp = mine.length >= start && mine.length <= end
        ? mine.length - start
        : null;
    return FeedPage(
      items: page.map(_backend.postFor).toList(),
      nextCursor: end < all.length ? '$end' : null,
      caughtUpIndex: caughtUp,
    );
  }

  @override
  Future<PostPage> getUserPosts(
    String userId, {
    ProfilePostTab tab = ProfilePostTab.posts,
    String? cursor,
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    _backend.requireUser(userId);
    if (tab == ProfilePostTab.likes && userId != me) {
      throw const ValidationFailure(
        'Only you can see the posts you liked.',
        code: 'forbidden',
      );
    }
    if (userId != me && _backend.isBlockedEitherWay(me, userId)) {
      throw const NotFoundFailure('That profile no longer exists.');
    }
    bool matches(PostRecord r) => switch (tab) {
      ProfilePostTab.posts =>
        r.authorId == userId &&
            (r.status == PostStatus.published || userId == me),
      ProfilePostTab.media =>
        r.authorId == userId &&
            r.hasPhoto &&
            (r.status == PostStatus.published || userId == me),
      ProfilePostTab.likes =>
        r.likedBy.contains(me) &&
            r.status == PostStatus.published &&
            !_backend.isBlockedEitherWay(me, r.authorId),
    };
    final records = _backend.posts.where(matches).toList()..sort(_newestFirst);
    return PostPage(items: records.map(_backend.postFor).toList());
  }

  @override
  Future<Post> getPost(String postId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final record = _requireVisible(postId, me);
    return _backend.postFor(record);
  }

  PostRecord _requireVisible(String postId, String me) {
    final record = _backend.requirePost(postId);
    final ok =
        record.authorId == me ||
        (record.status == PostStatus.published &&
            !_backend.isBlockedEitherWay(me, record.authorId));
    if (!ok) throw const NotFoundFailure('That post is no longer available.');
    return record;
  }

  @override
  Future<List<PostIntent>> getIntents() async {
    await _backend.simulateCall();
    return mockIntents;
  }

  @override
  Future<CreatedPost> createPost(NewPost post) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final intent = mockIntents
        .where((intent) => intent.id == post.intentId)
        .firstOrNull;
    if (post.intentId != null && intent == null) {
      throw const ValidationFailure('Choose one of the listed tags.');
    }
    final problem = postDraftProblem(
      text: post.text,
      hasPhoto: post.mediaId != null,
      intent: intent,
      event: post.event,
      now: _backend.clock(),
    );
    if (problem != null) throw ValidationFailure(problem);
    if (post.event != null && !(intent?.takesEvent ?? false)) {
      throw const ValidationFailure(
        'Only Going to and Event posts can have an event.',
      );
    }
    // The server's classifier (spec F4 step 2), played by the word list.
    final checked = [
      post.text,
      post.event?.title,
      post.event?.place,
      if (post.mediaId != null) post.mediaAlt,
    ].join(' ');
    if (!post.sendForReview && MockSafetyStore.wordList.flags(checked)) {
      throw const ValidationFailure(nudgeMessage, code: 'nudge');
    }
    String? eventId;
    final event = post.event;
    if (event != null) {
      final record = _backend.events.add(
        me.id,
        EventDraft(
          title: event.title.trim(),
          description: post.text.trim(),
          location: event.place.trim(),
          startTime: event.startsAt,
        ),
      );
      record.attendeeIds.add(me.id);
      eventId = record.id;
    }
    _created += 1;
    final record = PostRecord(
      id: 'p_new_$_created',
      authorId: me.id,
      text: post.text.trim(),
      createdAt: _backend.clock(),
      intentId: intent?.id,
      hasPhoto: post.mediaId != null,
      photoAlt: post.mediaId == null ? null : cleanPhotoAlt(post.mediaAlt),
      eventId: eventId,
      status: post.sendForReview ? PostStatus.held : PostStatus.published,
    )..commentsOff = post.commentsOff;
    _backend.posts.add(record);
    if (post.sendForReview) {
      final safety = _backend.safety;
      safety.reports.add(
        MockReport(
          id: safety.nextReportId(),
          targetType: 'post',
          targetId: record.id,
          ownerId: me.id,
          reason: QueueReason.heldPost,
          createdAt: _backend.clock(),
        ),
      );
    }
    _listChanges.add(null);
    return CreatedPost(
      post: _backend.postFor(record),
      reason: post.sendForReview ? 'review' : null,
    );
  }

  @override
  Future<void> deletePost(String postId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final record = _backend.requirePost(postId);
    if (record.authorId != me) {
      throw const NotFoundFailure('That post is no longer available.');
    }
    _backend.posts.remove(record);
    _listChanges.add(null);
  }

  @override
  Future<LikeState> setLiked(String postId, {required bool liked}) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final record = _requireVisible(postId, me);
    if (liked) {
      record.likedBy.add(me);
    } else {
      record.likedBy.remove(me);
    }
    _backend.notifyPostChanged(record);
    return LikeState(
      liked: liked,
      likeCount: record.baseLikeCount + record.likedBy.length,
    );
  }

  @override
  Future<void> setHidden(String postId, {required bool hidden}) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final record = _backend.requirePost(postId);
    if (hidden) {
      record.hiddenBy.add(me);
    } else {
      record.hiddenBy.remove(me);
    }
  }

  @override
  Future<ShareResult> share(String postId, ShareRequest request) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    _requireVisible(postId, me);
    if (request.targetCount == 0) {
      throw const ValidationFailure('Choose someone to send it to.');
    }
    var sent = 0;
    final failed = <ShareFailure>[];
    final note = request.note?.trim() ?? '';

    void send(String target, String conversationId) {
      _chat.addMessage(
        conversationId: conversationId,
        senderId: me,
        text: note,
        clientId: 'share:${request.key}:$target',
        type: MessageType.postShare,
        postId: postId,
      );
      sent += 1;
    }

    for (final conversationId in request.conversationIds) {
      try {
        _chat.requireConversation(conversationId, me);
        send(conversationId, conversationId);
      } on Failure catch (failure) {
        failed.add(
          ShareFailure(target: conversationId, message: failure.message),
        );
      }
    }
    for (final userId in request.userIds) {
      if (userId == me ||
          !_backend.users.containsKey(userId) ||
          _backend.isBlockedEitherWay(me, userId)) {
        failed.add(
          ShareFailure(
            target: userId,
            message: 'That account is not available.',
          ),
        );
        continue;
      }
      try {
        final record = _chat.directBetween(me, userId);
        send(userId, record.id);
      } on Failure catch (failure) {
        failed.add(ShareFailure(target: userId, message: failure.message));
      }
    }
    // A retry with the same key finds each message by its client id and
    // sends nothing new, as on the server.
    return ShareResult(sentCount: sent, failed: failed);
  }

  @override
  Future<List<PostEvent>> upcomingEvents() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final now = _backend.clock();
    final until = now.add(const Duration(days: 7));
    final seen = <String>{};
    final events = <PostEvent>[];
    for (final record in _backend.posts) {
      final eventId = record.eventId;
      if (eventId == null || !seen.add(eventId)) continue;
      if (record.authorId != me && !_visible(record, me)) continue;
      final event = _backend.events.require(eventId);
      if (event.startTime.isBefore(now) || !event.startTime.isBefore(until)) {
        continue;
      }
      events.add(
        PostEvent(
          id: event.id,
          title: event.title,
          startsAt: event.startTime,
          place: event.location,
          goingCount: event.attendeeIds.length,
          going: event.attendeeIds.contains(me),
        ),
      );
    }
    return events..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<GoingState> setGoing(String eventId, {required bool going}) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final event = _backend.events.require(eventId);
    if (going) {
      event.attendeeIds.add(me);
    } else if (event.hostId != me) {
      event.attendeeIds.remove(me);
    }
    _backend.events.notifyChanged(event);
    for (final record in _backend.posts) {
      if (record.eventId == eventId) _backend.notifyPostChanged(record);
    }
    return GoingState(
      going: event.attendeeIds.contains(me),
      goingCount: event.attendeeIds.length,
    );
  }

  @override
  Future<CommentPage> getComments(String postId, {String? cursor}) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final post = _requireVisible(postId, me);
    final start = cursor == null ? 0 : int.tryParse(cursor);
    if (start == null || start < 0) {
      throw const ValidationFailure('That cursor is not valid.');
    }
    final visible = _backend.comments
        .where(
          (c) =>
              c.postId == postId &&
              !c.removed &&
              !_backend.isBlockedEitherWay(me, c.authorId),
        )
        .toList();
    final end = (start + commentPageSize).clamp(0, visible.length);
    final page = start >= visible.length
        ? <CommentRecord>[]
        : visible.sublist(start, end);
    return CommentPage(
      items: [for (final c in page) _commentFor(c, me, post.authorId)],
      nextCursor: end < visible.length ? '$end' : null,
      commentCount: _backend.postFor(post).commentCount,
      commentsOff: post.commentsOff,
    );
  }

  @override
  Future<PostComment> addComment(String postId, String text) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final post = _requireVisible(postId, me.id);
    if (post.status != PostStatus.published || post.commentsOff) {
      throw const ValidationFailure(
        'Comments are turned off for this post.',
        code: 'comments_off',
      );
    }
    final problem = commentDraftProblem(text);
    if (problem != null) throw ValidationFailure(problem);
    // The same pre-post check as posts; a flagged comment is turned back.
    if (MockSafetyStore.wordList.flags(text)) {
      throw const ValidationFailure(nudgeMessage, code: 'nudge');
    }
    final record = CommentRecord(
      id: 'cm_new_${_backend.comments.length + 1}',
      postId: postId,
      authorId: me.id,
      text: text.trim(),
      createdAt: _backend.clock(),
    );
    _backend.comments.add(record);
    if (post.authorId != me.id) _notifyComment(post, me.id);
    _backend.notifyPostChanged(post);
    return _commentFor(record, me.id, post.authorId);
  }

  @override
  Future<void> deleteComment(String postId, String commentId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final post = _backend.requirePost(postId);
    final record = _backend.comments
        .where((c) => c.id == commentId && c.postId == postId && !c.removed)
        .firstOrNull;
    if (record == null || (record.authorId != me && post.authorId != me)) {
      throw const NotFoundFailure('That comment is no longer available.');
    }
    record.removed = true;
    _backend.notifyPostChanged(post);
  }

  @override
  Future<void> setCommentsOff(String postId, {required bool off}) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final post = _backend.requirePost(postId);
    if (post.authorId != me) {
      throw const NotFoundFailure('That post is no longer available.');
    }
    post.commentsOff = off;
    _backend.notifyPostChanged(post);
  }

  PostComment _commentFor(CommentRecord c, String me, String postAuthorId) =>
      PostComment(
        id: c.id,
        author: _backend.requireUser(c.authorId).toSummary(),
        text: c.text,
        createdAt: c.createdAt,
        mine: c.authorId == me,
        canDelete: c.authorId == me || postAuthorId == me,
      );

  /// One batched row per post, like likes; never the comment's text.
  void _notifyComment(PostRecord post, String commenterId) {
    final commenters = <String>[];
    for (final c in _backend.comments.reversed) {
      if (c.postId != post.id || c.removed || c.authorId == post.authorId) {
        continue;
      }
      if (!commenters.contains(c.authorId)) commenters.add(c.authorId);
    }
    final list = _backend.notifications.putIfAbsent(post.authorId, () => []);
    list.removeWhere(
      (n) => n.type == NotificationType.comment && n.postId == post.id,
    );
    list.insert(
      0,
      AppNotification(
        id: 'n_comment_${post.id}_${_backend.comments.length}',
        type: NotificationType.comment,
        createdAt: _backend.clock(),
        payload: {
          'postId': post.id,
          'count': commenters.length,
          'commenters': [
            for (final id in commenters.take(3))
              {'id': id, 'firstName': _backend.requireUser(id).firstName},
          ],
        },
      ),
    );
  }

  Future<void> dispose() => _listChanges.close();
}

/// Comments per page, as on the server.
const int commentPageSize = 30;

/// Newest first, with the id breaking ties so the order is total.
int _newestFirst(PostRecord a, PostRecord b) {
  final byTime = b.createdAt.compareTo(a.createdAt);
  return byTime != 0 ? byTime : b.id.compareTo(a.id);
}
