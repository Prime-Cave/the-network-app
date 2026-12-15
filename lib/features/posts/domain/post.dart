import 'package:equatable/equatable.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// What a post is for (spec F4): "Looking for", "Going to", and so on. The
/// list comes from the server so it can change without a release.
class PostIntent extends Equatable {
  const PostIntent({
    required this.id,
    required this.label,
    this.lead = '',
    this.placeholder = '',
  });

  final String id;
  final String label;

  /// The composer's lead line once this is picked, such as "Looking for…".
  final String lead;

  /// The example shown in the empty composer.
  final String placeholder;

  /// Going to and Event posts carry an event others can say they're going to.
  bool get takesEvent => eventIntentIds.contains(id);

  /// The intents whose posts carry an event (spec F17).
  static const Set<String> eventIntentIds = {'going_to', 'event'};

  @override
  List<Object?> get props => [id, label, lead, placeholder];
}

/// A post's photo, already re-encoded by the server with no location data.
class PostPhoto extends Equatable {
  const PostPhoto({
    required this.url,
    required this.thumbUrl,
    this.width,
    this.height,
    this.alt,
  });

  final String url;
  final String thumbUrl;
  final int? width;
  final int? height;

  /// The sharer's description of the photo (WCAG 1.1.1), or null.
  final String? alt;

  @override
  List<Object?> get props => [url, thumbUrl, width, height, alt];
}

/// The event on a Going to or Event post (spec F17).
class PostEvent extends Equatable {
  const PostEvent({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.place,
    this.goingCount = 0,
    this.going = false,
  });

  final String id;
  final String title;
  final DateTime startsAt;
  final String place;
  final int goingCount;

  /// The signed-in student tapped Going.
  final bool going;

  PostEvent copyWith({int? goingCount, bool? going}) => PostEvent(
    id: id,
    title: title,
    startsAt: startsAt,
    place: place,
    goingCount: goingCount ?? this.goingCount,
    going: going ?? this.going,
  );

  @override
  List<Object?> get props => [id, title, startsAt, place, goingCount, going];
}

/// Whether others can see a post.
enum PostStatus {
  published,

  /// Waiting for a moderator (spec F4). Only its author sees it.
  held,
}

/// A post as the signed-in student sees it.
class Post extends Equatable {
  const Post({
    required this.id,
    required this.author,
    required this.text,
    required this.createdAt,
    this.intent,
    this.photo,
    this.event,
    this.likeCount = 0,
    this.liked = false,
    this.mine = false,
    this.status = PostStatus.published,
    this.commentCount = 0,
    this.commentsOff = false,
  });

  final String id;
  final UserSummary author;
  final String text;
  final DateTime createdAt;
  final PostIntent? intent;
  final PostPhoto? photo;
  final PostEvent? event;
  final int likeCount;

  /// The signed-in student liked it.
  final bool liked;

  /// The signed-in student wrote it.
  final bool mine;
  final PostStatus status;

  /// Public comments under it.
  final int commentCount;

  /// Its author turned comments off.
  final bool commentsOff;

  bool get isHeld => status == PostStatus.held;

  Post copyWith({
    int? likeCount,
    bool? liked,
    PostEvent? event,
    int? commentCount,
    bool? commentsOff,
  }) => Post(
    id: id,
    author: author,
    text: text,
    createdAt: createdAt,
    intent: intent,
    photo: photo,
    event: event ?? this.event,
    likeCount: likeCount ?? this.likeCount,
    liked: liked ?? this.liked,
    mine: mine,
    status: status,
    commentCount: commentCount ?? this.commentCount,
    commentsOff: commentsOff ?? this.commentsOff,
  );

  @override
  List<Object?> get props => [
    id,
    author,
    text,
    createdAt,
    intent,
    photo,
    event,
    likeCount,
    liked,
    mine,
    status,
    commentCount,
    commentsOff,
  ];
}

/// One page of a profile's posts.
class PostPage extends Equatable {
  const PostPage({required this.items, this.nextCursor});

  final List<Post> items;

  /// Pass to the next request to continue. Null when there is nothing more.
  final String? nextCursor;

  @override
  List<Object?> get props => [items, nextCursor];
}

/// One page of the Home feed (spec F3): your people first, then More from
/// ALU.
class FeedPage extends Equatable {
  const FeedPage({required this.items, this.nextCursor, this.caughtUpIndex});

  final List<Post> items;
  final String? nextCursor;

  /// Where "You're caught up with your people" goes in [items], or null when
  /// this page doesn't reach it.
  final int? caughtUpIndex;

  @override
  List<Object?> get props => [items, nextCursor, caughtUpIndex];
}

/// The event fields of a Going to or Event post.
class NewEvent extends Equatable {
  const NewEvent({
    required this.title,
    required this.startsAt,
    required this.place,
  });

  final String title;
  final DateTime startsAt;
  final String place;

  @override
  List<Object?> get props => [title, startsAt, place];
}

/// What the student is posting.
class NewPost extends Equatable {
  const NewPost({
    required this.text,
    this.intentId,
    this.mediaId,
    this.mediaAlt,
    this.event,
    this.sendForReview = false,
    this.commentsOff = false,
  });

  final String text;
  final String? intentId;

  /// An uploaded photo (MediaRepository, public scope).
  final String? mediaId;

  /// "Describe this photo", up to 120 characters.
  final String? mediaAlt;
  final NewEvent? event;

  /// After the nudge (spec F4 step 4): hold it for a moderator instead of
  /// publishing.
  final bool sendForReview;

  /// "Allow comments" switched off in the composer.
  final bool commentsOff;

  NewPost copyWith({bool? sendForReview}) => NewPost(
    text: text,
    intentId: intentId,
    mediaId: mediaId,
    mediaAlt: mediaAlt,
    event: event,
    sendForReview: sendForReview ?? this.sendForReview,
    commentsOff: commentsOff,
  );

  @override
  List<Object?> get props => [
    text,
    intentId,
    mediaId,
    mediaAlt,
    event,
    sendForReview,
    commentsOff,
  ];
}

/// What happened to a new post.
class CreatedPost extends Equatable {
  const CreatedPost({required this.post, this.reason});

  final Post post;

  /// Why it was held, when it was.
  final String? reason;

  bool get held => post.isHeld;

  @override
  List<Object?> get props => [post, reason];
}

/// A like's state after the server has it.
class LikeState extends Equatable {
  const LikeState({required this.liked, required this.likeCount});

  final bool liked;
  final int likeCount;

  @override
  List<Object?> get props => [liked, likeCount];
}

/// Going's state after the server has it.
class GoingState extends Equatable {
  const GoingState({required this.going, required this.goingCount});

  final bool going;
  final int goingCount;

  @override
  List<Object?> get props => [going, goingCount];
}

/// Who to send a post to (spec F5).
class ShareRequest extends Equatable {
  const ShareRequest({
    required this.key,
    this.conversationIds = const [],
    this.userIds = const [],
    this.note,
  });

  /// The same for every retry of one send, so the server makes no
  /// duplicates.
  final String key;
  final List<String> conversationIds;
  final List<String> userIds;
  final String? note;

  int get targetCount => conversationIds.length + userIds.length;

  @override
  List<Object?> get props => [key, conversationIds, userIds, note];
}

/// One target a share couldn't reach.
class ShareFailure extends Equatable {
  const ShareFailure({required this.target, required this.message});

  final String target;
  final String message;

  @override
  List<Object?> get props => [target, message];
}

/// How a share went.
class ShareResult extends Equatable {
  const ShareResult({required this.sentCount, this.failed = const []});

  final int sentCount;
  final List<ShareFailure> failed;

  @override
  List<Object?> get props => [sentCount, failed];
}

/// The profile tabs (spec F8).
enum ProfilePostTab {
  posts('Posts'),
  media('Media'),

  /// Only on your own profile.
  likes('Likes');

  const ProfilePostTab(this.label);

  final String label;
}

/// What's wrong with a draft, or null when it can be posted.
String? postDraftProblem({
  required String text,
  required bool hasPhoto,
  PostIntent? intent,
  NewEvent? event,
  required DateTime now,
}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty && !hasPhoto) return 'Write something or add a photo.';
  if (trimmed.length > AppConfig.postMaxLength) {
    return 'Posts can be up to ${AppConfig.postMaxLength} characters.';
  }
  if (intent != null && intent.takesEvent) {
    if (event == null) return 'Add the event: what, when and where.';
    final title = event.title.trim();
    if (title.length < 3 || title.length > 80) {
      return 'Give the event a title of 3 to 80 characters.';
    }
    final place = event.place.trim();
    if (place.length < 2 || place.length > 80) {
      return 'Say where it is, in 2 to 80 characters.';
    }
    if (event.startsAt.isBefore(now.subtract(const Duration(days: 1)))) {
      return 'Choose a date that has not passed.';
    }
    if (event.startsAt.isAfter(now.add(const Duration(days: 365)))) {
      return 'Choose a date within the next year.';
    }
  }
  return null;
}

/// The public link to a post (spec F5). The domain is still a placeholder
/// in the spec, so it comes from [AppConfig.shareLinkBase].
String postLink(String postId) =>
    '${AppConfig.shareLinkBase}/p/${Uri.encodeComponent(postId)}';
