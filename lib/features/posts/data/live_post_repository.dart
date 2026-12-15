import 'dart:async';

import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_comment.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';

/// [PostRepository] against the API (spec F3, F4, F5, F17).
class LivePostRepository implements PostRepository {
  LivePostRepository(this._api);

  final AuthorizedApi _api;
  final StreamController<Post> _postUpdates = StreamController.broadcast();
  final StreamController<void> _listChanges = StreamController.broadcast();

  /// Kept so a like or Going can be told to every list showing the post.
  final Map<String, Post> _known = {};

  @override
  Stream<Post> get postUpdates => _postUpdates.stream;

  @override
  Stream<void> get listChanges => _listChanges.stream;

  String _id(String id) => Uri.encodeComponent(id);

  List<Post> _posts(Object? items) {
    final posts = [
      for (final row in _list(items))
        if (row is Map<String, Object?>) postFromJson(row),
    ];
    for (final post in posts) {
      _known[post.id] = post;
    }
    return posts;
  }

  @override
  Future<FeedPage> getFeed({String? cursor}) async {
    final body = _map(
      await _api.get('/feed', query: {if (cursor != null) 'cursor': cursor}),
    );
    return FeedPage(
      items: _posts(body['items']),
      nextCursor: body['nextCursor'] as String?,
      caughtUpIndex: (body['caughtUpIndex'] as num?)?.toInt(),
    );
  }

  @override
  Future<PostPage> getUserPosts(
    String userId, {
    ProfilePostTab tab = ProfilePostTab.posts,
    String? cursor,
  }) async {
    final body = _map(
      await _api.get(
        '/users/${_id(userId)}/posts',
        query: {'tab': tab.name, if (cursor != null) 'cursor': cursor},
      ),
    );
    return PostPage(
      items: _posts(body['items']),
      nextCursor: body['nextCursor'] as String?,
    );
  }

  @override
  Future<Post> getPost(String postId) async {
    final post = postFromJson(_map(await _api.get('/posts/${_id(postId)}')));
    _known[post.id] = post;
    return post;
  }

  @override
  Future<List<PostIntent>> getIntents() async {
    final body = await _api.get('/intents');
    return [
      for (final row in _list(body))
        if (row is Map<String, Object?>) intentFromJson(row),
    ];
  }

  @override
  Future<CreatedPost> createPost(NewPost post) async {
    final event = post.event;
    final body = _map(
      await _api.post('/posts', {
        'text': post.text.trim(),
        if (post.intentId != null) 'intentId': post.intentId,
        if (post.mediaId != null) 'mediaId': post.mediaId,
        if (post.mediaId != null && (post.mediaAlt?.trim() ?? '').isNotEmpty)
          'mediaAlt': post.mediaAlt!.trim(),
        if (event != null)
          'event': {
            'title': event.title.trim(),
            'startsAt': event.startsAt.toUtc().toIso8601String(),
            'place': event.place.trim(),
          },
        if (post.sendForReview) 'sendForReview': true,
        if (post.commentsOff) 'commentsOff': true,
      }),
    );
    final created = postFromJson(_map(body['post']));
    _known[created.id] = created;
    _listChanges.add(null);
    return CreatedPost(post: created, reason: body['reason'] as String?);
  }

  @override
  Future<void> deletePost(String postId) async {
    await _api.delete('/posts/${_id(postId)}');
    _known.remove(postId);
    _listChanges.add(null);
  }

  @override
  Future<LikeState> setLiked(String postId, {required bool liked}) async {
    final path = '/posts/${_id(postId)}/like';
    final body = _map(liked ? await _api.post(path) : await _api.delete(path));
    final state = LikeState(
      liked: body['liked'] == true,
      likeCount: (body['likeCount'] as num?)?.toInt() ?? 0,
    );
    final known = _known[postId];
    if (known != null) {
      final updated = known.copyWith(
        liked: state.liked,
        likeCount: state.likeCount,
      );
      _known[postId] = updated;
      _postUpdates.add(updated);
    }
    return state;
  }

  @override
  Future<void> setHidden(String postId, {required bool hidden}) async {
    final path = '/posts/${_id(postId)}/hide';
    hidden ? await _api.post(path) : await _api.delete(path);
  }

  @override
  Future<ShareResult> share(String postId, ShareRequest request) async {
    final note = request.note?.trim() ?? '';
    final body = _map(
      await _api.post('/posts/${_id(postId)}/share', {
        'key': request.key,
        if (request.conversationIds.isNotEmpty)
          'conversationIds': request.conversationIds,
        if (request.userIds.isNotEmpty) 'userIds': request.userIds,
        if (note.isNotEmpty) 'note': note,
      }),
    );
    return ShareResult(
      sentCount: _list(body['sent']).length,
      failed: [
        for (final row in _list(body['failed']))
          if (row is Map<String, Object?>)
            ShareFailure(
              target: row['target'] as String? ?? '',
              message: row['message'] as String? ?? "Couldn't send.",
            ),
      ],
    );
  }

  @override
  Future<List<PostEvent>> upcomingEvents() async {
    final body = await _api.get('/events/upcoming');
    return [
      for (final row in _list(body))
        if (row is Map<String, Object?>) postEventFromJson(row),
    ];
  }

  @override
  Future<GoingState> setGoing(String eventId, {required bool going}) async {
    final path = '/events/${_id(eventId)}/rsvp';
    final body = _map(going ? await _api.post(path) : await _api.delete(path));
    final state = GoingState(
      going: body['going'] == true,
      goingCount: (body['goingCount'] as num?)?.toInt() ?? 0,
    );
    for (final post in _known.values.toList()) {
      final event = post.event;
      if (event == null || event.id != eventId) continue;
      final updated = post.copyWith(
        event: event.copyWith(going: state.going, goingCount: state.goingCount),
      );
      _known[post.id] = updated;
      _postUpdates.add(updated);
    }
    return state;
  }

  @override
  Future<CommentPage> getComments(String postId, {String? cursor}) async {
    final body = _map(
      await _api.get(
        '/posts/${_id(postId)}/comments',
        query: {if (cursor != null) 'cursor': cursor},
      ),
    );
    final page = CommentPage(
      items: [
        for (final row in _list(body['items']))
          if (row is Map<String, Object?>) commentFromJson(row),
      ],
      nextCursor: body['nextCursor'] as String?,
      commentCount: (body['commentCount'] as num?)?.toInt() ?? 0,
      commentsOff: body['commentsOff'] == true,
    );
    _update(
      postId,
      (p) => p.copyWith(
        commentCount: page.commentCount,
        commentsOff: page.commentsOff,
      ),
    );
    return page;
  }

  @override
  Future<PostComment> addComment(String postId, String text) async {
    final comment = commentFromJson(
      _map(
        await _api.post('/posts/${_id(postId)}/comments', {
          'text': text.trim(),
        }),
      ),
    );
    _update(postId, (p) => p.copyWith(commentCount: p.commentCount + 1));
    return comment;
  }

  @override
  Future<void> deleteComment(String postId, String commentId) async {
    await _api.delete('/posts/${_id(postId)}/comments/${_id(commentId)}');
    _update(
      postId,
      (p) =>
          p.copyWith(commentCount: p.commentCount > 0 ? p.commentCount - 1 : 0),
    );
  }

  @override
  Future<void> setCommentsOff(String postId, {required bool off}) async {
    await _api.patch('/posts/${_id(postId)}', {'commentsOff': off});
    _update(postId, (p) => p.copyWith(commentsOff: off));
  }

  /// Changes a known post and tells every list showing it.
  void _update(String postId, Post Function(Post) change) {
    final known = _known[postId];
    if (known == null) return;
    final updated = change(known);
    _known[postId] = updated;
    _postUpdates.add(updated);
  }
}

PostComment commentFromJson(Map<String, Object?> json) => PostComment(
  id: json['id'] as String? ?? '',
  author: userSummaryFromJson(_map(json['author'])),
  text: json['text'] as String? ?? '',
  createdAt:
      DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
      DateTime.fromMillisecondsSinceEpoch(0),
  mine: json['mine'] == true,
  canDelete: json['canDelete'] == true,
);

PostIntent intentFromJson(Map<String, Object?> json) => PostIntent(
  id: json['id'] as String? ?? '',
  label: json['label'] as String? ?? '',
  lead: json['lead'] as String? ?? '',
  placeholder: json['placeholder'] as String? ?? '',
);

Post postFromJson(Map<String, Object?> json) {
  final intent = json['intent'];
  final photo = json['photo'];
  final event = json['event'];
  return Post(
    id: json['id'] as String? ?? '',
    author: userSummaryFromJson(_map(json['author'])),
    text: json['text'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    intent: intent is Map<String, Object?> ? intentFromJson(intent) : null,
    photo: photo is Map<String, Object?>
        ? PostPhoto(
            url: photo['url'] as String? ?? '',
            thumbUrl:
                photo['thumbUrl'] as String? ?? photo['url'] as String? ?? '',
            width: (photo['width'] as num?)?.toInt(),
            height: (photo['height'] as num?)?.toInt(),
            alt: photo['alt'] as String?,
          )
        : null,
    event: event is Map<String, Object?> ? postEventFromJson(event) : null,
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
    liked: json['liked'] == true,
    mine: json['mine'] == true,
    status: json['status'] == 'held' ? PostStatus.held : PostStatus.published,
    commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
    commentsOff: json['commentsOff'] == true,
  );
}

PostEvent postEventFromJson(Map<String, Object?> json) => PostEvent(
  id: json['id'] as String? ?? '',
  title: json['title'] as String? ?? '',
  startsAt:
      DateTime.tryParse(json['startsAt'] as String? ?? '')?.toLocal() ??
      DateTime.fromMillisecondsSinceEpoch(0),
  place: json['place'] as String? ?? '',
  goingCount: (json['goingCount'] as num?)?.toInt() ?? 0,
  going: json['going'] == true,
);

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];
