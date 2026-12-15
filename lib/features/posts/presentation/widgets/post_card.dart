import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_motion.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/utils/post_text_parser.dart';
import 'package:the_network_app/core/widgets/cg/app_menu_button.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';
import 'package:the_network_app/features/posts/domain/post.dart';

/// What the ••• menu on a post offers (spec F3).
enum PostMenuAction {
  report,
  hide,
  block,
  copyLink,
  delete,

  /// Your own post: turn comments off, or back on.
  toggleComments,
}

/// One post (spec F3): author, intent badge, text with tappable hashtags,
/// photo, event with Going, and the Like / Comment / Reply / Send / •••
/// row.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.onLike,
    this.onComments,
    this.onReply,
    this.onSend,
    this.onMenu,
    this.onGoing,
    this.onOpenAuthor,
    this.onOpenPhoto,
    this.now,
  });

  final Post post;
  final VoidCallback onLike;

  /// Opens the public comments (owner decision, 13 November).
  final VoidCallback? onComments;

  /// Opens a private chat with the author, the post quoted. Null on your
  /// own posts.
  final VoidCallback? onReply;
  final VoidCallback? onSend;
  final ValueChanged<PostMenuAction>? onMenu;
  final VoidCallback? onGoing;
  final VoidCallback? onOpenAuthor;
  final VoidCallback? onOpenPhoto;

  /// The current time, injectable so tests get stable timestamps.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final clock = now ?? DateTime.now();
    final event = post.event;
    final photo = post.photo;
    return Container(
      key: Key('post-${post.id}'),
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: t.shadowRaised,
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (post.isHeld) const _HeldBanner(),
          _Header(post: post, now: clock, onOpenAuthor: onOpenAuthor),
          if (post.intent != null) ...[
            const SizedBox(height: AppSpace.s2),
            Tag.intent(label: post.intent!.label),
          ],
          if (post.text.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s2),
            _PostText(text: post.text),
          ],
          if (photo != null) ...[
            const SizedBox(height: AppSpace.s3),
            _Photo(
              photo: photo,
              label: photoLabel(photo.alt, post.author.displayName),
              onOpen: onOpenPhoto,
            ),
          ],
          if (event != null) ...[
            const SizedBox(height: AppSpace.s3),
            _EventBlock(
              event: event,
              now: clock,
              mine: post.mine,
              onGoing: onGoing,
            ),
          ],
          const SizedBox(height: AppSpace.s1),
          _Actions(
            post: post,
            onLike: onLike,
            onComments: post.isHeld ? null : onComments,
            onReply: onReply,
            onSend: post.isHeld ? null : onSend,
            onMenu: onMenu,
          ),
        ],
      ),
    );
  }
}

class _HeldBanner extends StatelessWidget {
  const _HeldBanner();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s2),
      child: Row(
        children: [
          Icon(Icons.hourglass_top_rounded, size: 16, color: t.muted),
          const SizedBox(width: AppSpace.s1),
          Expanded(
            child: Text(
              "Held for review. We'll let you know.",
              style: AppText.meta.copyWith(color: t.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.post,
    required this.now,
    required this.onOpenAuthor,
  });

  final Post post;
  final DateTime now;
  final VoidCallback? onOpenAuthor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final author = post.author;
    final row = Row(
      children: [
        TiltedAvatar(
          userId: author.id,
          name: author.displayName,
          photoUrl: author.photoUrl,
          size: 42,
          tilt: 0,
          raised: false,
        ),
        const SizedBox(width: AppSpace.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                author.displayName,
                style: AppText.bodyStrong.copyWith(color: t.text),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '@${author.username} · '
                '${formatRelativeTime(post.createdAt, now: now)}',
                style: AppText.meta.copyWith(color: t.muted),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
    final open = onOpenAuthor;
    if (open == null) return row;
    return Semantics(
      button: true,
      label: "Open ${author.displayName}'s profile",
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: row,
      ),
    );
  }
}

/// Hashtags are styled text only until hashtag search exists: nothing to
/// tap means nothing that does nothing (design audit item 10).
class _PostText extends StatelessWidget {
  const _PostText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Text.rich(
      TextSpan(
        children: [
          for (final segment in parsePostText(text))
            TextSpan(
              text: segment.text,
              style: segment.isHashtag
                  ? AppText.bodyStrong.copyWith(color: t.accent)
                  : null,
            ),
        ],
      ),
      style: AppText.body.copyWith(color: t.text),
    );
  }
}

/// 4:3, radius 16 (spec F3). Tap to view full screen.
class _Photo extends StatelessWidget {
  const _Photo({
    required this.photo,
    required this.label,
    required this.onOpen,
  });

  final PostPhoto photo;

  /// What a screen reader says: the description, or who shared it.
  final String label;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final placeholder = ColoredBox(
      color: t.sunk,
      child: Center(child: Icon(Icons.image_outlined, color: t.muted)),
    );
    final url = photo.thumbUrl.isNotEmpty ? photo.thumbUrl : photo.url;
    return Semantics(
      button: onOpen != null,
      image: true,
      label: label,
      hint: onOpen != null ? 'Opens full screen' : null,
      // The child's tap is hidden with its semantics, so give it back here.
      onTap: onOpen,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onOpen,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.input),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: url.isEmpty
                ? placeholder
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
          ),
        ),
      ),
    );
  }
}

class _EventBlock extends StatelessWidget {
  const _EventBlock({
    required this.event,
    required this.now,
    required this.mine,
    required this.onGoing,
  });

  final PostEvent event;
  final DateTime now;
  final bool mine;
  final VoidCallback? onGoing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final going = event.going;
    final count = event.goingCount;
    return Container(
      key: const Key('post-event'),
      padding: const EdgeInsets.all(AppSpace.s3),
      decoration: BoxDecoration(
        color: t.sunk,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          Icon(Icons.event_rounded, color: t.accent),
          const SizedBox(width: AppSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: AppText.bodyStrong.copyWith(color: t.text),
                ),
                Text(
                  '${formatEventTime(event.startsAt, null, now: now)} · '
                  '${event.place}',
                  style: AppText.meta.copyWith(color: t.muted),
                ),
                Text(
                  count == 1 ? '1 going' : '$count going',
                  style: AppText.meta.copyWith(color: t.muted),
                ),
              ],
            ),
          ),
          if (!mine && onGoing != null)
            Semantics(
              button: true,
              toggled: going,
              label: going ? 'Going. Tap to undo.' : 'Going',
              excludeSemantics: true,
              child: AppChoiceChip(
                key: const Key('post-going'),
                label: going ? 'Going ✓' : 'Going',
                selected: going,
                onTap: onGoing,
              ),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.post,
    required this.onLike,
    required this.onComments,
    required this.onReply,
    required this.onSend,
    required this.onMenu,
  });

  final Post post;
  final VoidCallback onLike;
  final VoidCallback? onComments;
  final VoidCallback? onReply;
  final VoidCallback? onSend;
  final ValueChanged<PostMenuAction>? onMenu;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final onMenu = this.onMenu;
    return Row(
      children: [
        _LikeButton(post: post, onPressed: post.isHeld ? null : onLike),
        if (onComments != null)
          _CommentButton(count: post.commentCount, onPressed: onComments!),
        if (onReply != null)
          IconButton(
            key: const Key('post-reply'),
            tooltip: 'Reply privately',
            onPressed: onReply,
            icon: Icon(Icons.forum_outlined, color: t.text),
          ),
        if (onSend != null)
          IconButton(
            key: const Key('post-send'),
            tooltip: 'Send',
            onPressed: onSend,
            icon: Icon(Icons.send_outlined, color: t.text),
          ),
        const Spacer(),
        if (onMenu != null)
          AppMenuButton<PostMenuAction>(
            key: const Key('post-menu'),
            tooltip: 'Post options',
            onSelected: onMenu,
            items: [
              if (post.mine) ...[
                if (!post.isHeld)
                  AppMenuItem(
                    value: PostMenuAction.toggleComments,
                    label: post.commentsOff
                        ? 'Turn on comments'
                        : 'Turn off comments',
                  ),
                const AppMenuItem(
                  value: PostMenuAction.delete,
                  label: 'Delete post',
                ),
              ] else ...[
                const AppMenuItem(
                  value: PostMenuAction.report,
                  label: 'Report',
                ),
                const AppMenuItem(
                  value: PostMenuAction.hide,
                  label: 'Hide this post',
                ),
                AppMenuItem(
                  value: PostMenuAction.block,
                  label: 'Block @${post.author.username}',
                ),
              ],
              if (!post.isHeld)
                const AppMenuItem(
                  value: PostMenuAction.copyLink,
                  label: 'Copy link',
                ),
            ],
          ),
      ],
    );
  }
}

/// The speech bubble and the comment count; opens the comments.
class _CommentButton extends StatelessWidget {
  const _CommentButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: 'Comments',
      value: count == 1 ? '1 comment' : '$count comments',
      excludeSemantics: true,
      child: InkWell(
        key: const Key('post-comments'),
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.mode_comment_outlined, color: t.text),
                if (count > 0) ...[
                  const SizedBox(width: AppSpace.s1),
                  Text(
                    formatCompactCount(count),
                    style: AppText.meta.copyWith(color: t.text),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The heart fills with the `like` colour and pops (spec F3).
class _LikeButton extends StatefulWidget {
  const _LikeButton({required this.post, required this.onPressed});

  final Post post;
  final VoidCallback? onPressed;

  @override
  State<_LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<_LikeButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(vsync: this, duration: AppDurations.tap);
    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1, end: 1.3), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.3, end: 1), weight: 50),
    ]).animate(CurvedAnimation(parent: _pop, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(_LikeButton old) {
    super.didUpdateWidget(old);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!old.post.liked && widget.post.liked && !reduceMotion) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final liked = widget.post.liked;
    final count = widget.post.likeCount;
    return Semantics(
      button: true,
      toggled: liked,
      label: liked ? 'Unlike' : 'Like',
      value: count == 1 ? '1 like' : '$count likes',
      excludeSemantics: true,
      child: InkWell(
        key: const Key('post-like'),
        onTap: widget.onPressed,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ScaleTransition(
                  scale: _scale,
                  child: Icon(
                    liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: liked ? t.like : t.text,
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: AppSpace.s1),
                  Text(
                    formatCompactCount(count),
                    style: AppText.meta.copyWith(color: t.text),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
