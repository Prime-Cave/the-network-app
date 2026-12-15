import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_comment.dart';

/// Posts, the Home feed, likes, hiding, sharing and Going (spec F3, F4, F5,
/// F17).
///
/// Every method throws a `Failure` subtype on error.
abstract interface class PostRepository {
  /// Emits a post whenever the signed-in student changes it elsewhere (a
  /// like, Going), so every list showing it stays in step.
  Stream<Post> get postUpdates;

  /// Emits whenever the set of posts changes (a new post, a hide, a delete),
  /// so lists can refresh.
  Stream<void> get listChanges;

  /// Your people first, newest first, then More from ALU.
  Future<FeedPage> getFeed({String? cursor});

  /// A profile tab. [ProfilePostTab.likes] only works for yourself.
  Future<PostPage> getUserPosts(
    String userId, {
    ProfilePostTab tab = ProfilePostTab.posts,
    String? cursor,
  });

  Future<Post> getPost(String postId);

  /// The intent tags for the composer, in order.
  Future<List<PostIntent>> getIntents();

  Future<CreatedPost> createPost(NewPost post);

  /// Your own posts only.
  Future<void> deletePost(String postId);

  Future<LikeState> setLiked(String postId, {required bool liked});

  /// "Hide this post"; `hidden: false` is Undo.
  Future<void> setHidden(String postId, {required bool hidden});

  /// Sends the post into chats and to people (spec F5).
  Future<ShareResult> share(String postId, ShareRequest request);

  /// Going on an event post.
  Future<GoingState> setGoing(String eventId, {required bool going});

  /// "Where are you going this week?": events in the next 7 days the
  /// student may see, soonest first.
  Future<List<PostEvent>> upcomingEvents();

  /// A post's public comments, oldest first.
  Future<CommentPage> getComments(String postId, {String? cursor});

  /// Adds a comment. A flagged one fails with code `nudge` and isn't saved;
  /// comments turned off fail with code `comments_off`.
  Future<PostComment> addComment(String postId, String text);

  /// By the comment's author or the post's author.
  Future<void> deleteComment(String postId, String commentId);

  /// The post's author turns comments off or back on.
  Future<void> setCommentsOff(String postId, {required bool off});
}
