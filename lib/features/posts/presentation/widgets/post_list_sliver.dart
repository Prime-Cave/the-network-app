import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/presentation/comments_sheet.dart';
import 'package:the_network_app/features/posts/presentation/post_list_cubit.dart';
import 'package:the_network_app/features/posts/presentation/share_sheet.dart';
import 'package:the_network_app/features/posts/presentation/widgets/post_card.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/presentation/report_sheet.dart';

/// Renders a [PostsCubit] as a sliver: skeletons, error, empty, the posts
/// with every action wired, the caught-up divider, and paging. Must be
/// placed inside a `CustomScrollView`.
class PostListSliver extends StatelessWidget {
  const PostListSliver({
    super.key,
    required this.cubit,
    required this.emptyMessage,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.emptyState,
    this.onOpenAuthor,
    this.showCaughtUp = false,
    this.universityName = 'your university',
    this.now,
  });

  final PostsCubit cubit;

  /// The one line in the dashed empty card.
  final String emptyMessage;

  /// The empty card's one button, such as "Meet people".
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;

  /// Replaces the default empty card entirely.
  final Widget? emptyState;

  /// Opens a post author's profile. When null, authors are not tappable.
  final ValueChanged<UserSummary>? onOpenAuthor;

  /// The Home feed's "You're caught up" divider and More from ALU title.
  final bool showCaughtUp;

  /// For the "More from" title (never hard-coded; see Universities).
  final String universityName;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PostsCubit, PostListState>(
      bloc: cubit,
      listenWhen: (previous, current) =>
          current.actionFailure != null &&
          previous.actionFailure != current.actionFailure,
      listener: (context, state) {
        final failure = state.actionFailure;
        if (failure != null) showAppToast(context, failure.message);
      },
      builder: (context, state) {
        switch (state.status) {
          case PostListStatus.initial:
          case PostListStatus.loading:
            return SliverList.list(
              children: const [
                SizedBox(height: AppSpace.s4),
                PostSkeleton(),
                SizedBox(height: AppSpace.s4),
                PostSkeleton(),
                SizedBox(height: AppSpace.s4),
                PostSkeleton(),
              ],
            );
          case PostListStatus.failure:
            return SliverToBoxAdapter(
              child: ErrorView(
                message:
                    state.failure?.message ??
                    "These posts didn't load. Check your connection and try again.",
                onRetry: cubit.load,
              ),
            );
          case PostListStatus.loaded:
            if (state.posts.isEmpty) {
              return SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (state.offline) const _OfflineStrip(),
                    emptyState ??
                        Padding(
                          padding: const EdgeInsets.all(AppSpace.s4),
                          child: EmptyState(
                            key: const Key('posts-empty'),
                            message: emptyMessage,
                            actionLabel: emptyActionLabel,
                            onAction: onEmptyAction,
                          ),
                        ),
                  ],
                ),
              );
            }
            return _loaded(context, state);
        }
      },
    );
  }

  Widget _loaded(BuildContext context, PostListState state) {
    final showFooter =
        state.hasMore || state.isLoadingMore || state.loadMoreFailure != null;
    final caughtUp = showCaughtUp ? state.caughtUpIndex : null;
    // Rows: [offline strip], posts with the divider before index caughtUp,
    // [footer].
    final rows = <Widget Function()>[
      if (state.offline) () => const _OfflineStrip(),
      for (var i = 0; i < state.posts.length; i++) ...[
        if (i == caughtUp)
          () => CaughtUpDivider(universityName: universityName),
        () => _card(context, state.posts[i]),
      ],
      if (caughtUp != null && caughtUp >= state.posts.length && !state.hasMore)
        () => CaughtUpDivider(universityName: universityName, moreEmpty: true),
      if (showFooter)
        () => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
          child: _PageFooter(state: state, onLoadMore: cubit.loadMore),
        ),
    ];
    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
      sliver: SliverList.separated(
        itemCount: rows.length,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSpace.s4),
        itemBuilder: (context, index) => rows[index](),
      ),
    );
  }

  Widget _card(BuildContext context, Post post) {
    final onOpenAuthor = this.onOpenAuthor;
    final canReply = !post.mine && !post.isHeld;
    return PostCard(
      key: ValueKey(post.id),
      post: post,
      now: now,
      onLike: () => cubit.toggleLike(post.id),
      onComments: () => showCommentsSheet(
        context,
        post,
        universityName: universityName,
        now: now,
      ),
      onReply: canReply ? () => _reply(context, post) : null,
      onSend: () => showShareSheet(context, post),
      onGoing: post.event == null ? null : () => cubit.toggleGoing(post.id),
      onMenu: (action) => _onMenu(context, post, action),
      onOpenAuthor: onOpenAuthor == null
          ? null
          : () => onOpenAuthor(post.author),
      onOpenPhoto: post.photo == null || post.photo!.url.isEmpty
          ? null
          : () => showPhotoViewer(
              context,
              post.photo!.url,
              semanticLabel: photoLabel(
                post.photo!.alt,
                post.author.displayName,
              ),
            ),
    );
  }

  /// Reply opens a private chat with the author, the post quoted (spec F3).
  /// Public comments are separate (owner decision, 13 November).
  void _reply(BuildContext context, Post post) {
    context.push(
      Routes.directChat(post.author.id),
      extra: SharedPost(
        id: post.id,
        author: post.author,
        text: post.text,
        photoUrl: post.photo?.thumbUrl,
      ),
    );
  }

  Future<void> _onMenu(
    BuildContext context,
    Post post,
    PostMenuAction action,
  ) async {
    switch (action) {
      case PostMenuAction.report:
        final receipt = await showReportSheet(
          context,
          target: ReportTarget.post,
          targetId: post.id,
          ownerUsername: post.author.username,
          universityName: universityName,
        );
        if (receipt == null) return;
        // The report hid the post for me; blocking or hiding hides the rest.
        cubit.dropPost(post.id);
        if (receipt.hidden) cubit.dropAuthor(post.author.id);
      case PostMenuAction.hide:
        final hidden = await cubit.hide(post.id);
        if (hidden != null && context.mounted) {
          showAppToast(
            context,
            'Post hidden',
            onUndo: () => cubit.undoHide(hidden),
          );
        }
      case PostMenuAction.block:
        final name = post.author.displayName;
        final confirmed = await showConfirmSheet(
          context,
          title: 'Block @${post.author.username}?',
          message:
              "$name won't be able to see your profile or posts, or message "
              "you. They won't be told.",
          confirmLabel: 'Block',
          destructive: true,
        );
        if (!confirmed || !context.mounted) return;
        try {
          await context.read<ProfileRepository>().block(post.author.id);
          cubit.dropAuthor(post.author.id);
          if (context.mounted) {
            showAppToast(context, 'Blocked @${post.author.username}');
          }
        } catch (_) {
          if (context.mounted) {
            showAppToast(context, "Couldn't block. Try again.");
          }
        }
      case PostMenuAction.copyLink:
        await Clipboard.setData(ClipboardData(text: postLink(post.id)));
        if (context.mounted) showAppToast(context, 'Link copied');
      case PostMenuAction.toggleComments:
        final off = !post.commentsOff;
        final done = await cubit.setCommentsOff(post.id, off: off);
        if (done && context.mounted) {
          showAppToast(
            context,
            off ? 'Comments turned off' : 'Comments turned on',
          );
        }
      case PostMenuAction.delete:
        final confirmed = await showConfirmSheet(
          context,
          title: 'Delete this post?',
          message: 'It goes for everyone, including anyone you sent it to.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!confirmed) return;
        final deleted = await cubit.delete(post.id);
        if (deleted && context.mounted) showAppToast(context, 'Post deleted');
    }
  }
}

/// "You're caught up with your people", then the "More from" (university)
/// title (spec F3).
class CaughtUpDivider extends StatelessWidget {
  const CaughtUpDivider({
    super.key,
    required this.universityName,
    this.moreEmpty = false,
  });

  final String universityName;

  /// Nobody outside your people has posted.
  final bool moreEmpty;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      key: const Key('feed-caught-up'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Divider(color: t.line)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s3),
                child: Text(
                  "You're caught up with your people",
                  style: AppText.meta.copyWith(color: t.muted),
                ),
              ),
              Expanded(child: Divider(color: t.line)),
            ],
          ),
          if (!moreEmpty) ...[
            const SizedBox(height: AppSpace.s4),
            Semantics(
              header: true,
              child: Text(
                'More from $universityName',
                style: AppText.section.copyWith(color: t.text),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OfflineStrip extends StatelessWidget {
  const _OfflineStrip();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const Key('feed-offline'),
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s3,
        vertical: AppSpace.s2,
      ),
      decoration: BoxDecoration(
        color: t.sunk,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 16, color: t.muted),
          const SizedBox(width: AppSpace.s2),
          Text('Offline', style: AppText.meta.copyWith(color: t.muted)),
        ],
      ),
    );
  }
}

/// A grey stand-in for a post while the feed loads (spec F3: "3 skeleton
/// cards").
class PostSkeleton extends StatelessWidget {
  const PostSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget bar(double width, [double height = 12]) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: t.sunk,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
    );
    return Semantics(
      label: 'Loading post',
      child: ExcludeSemantics(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
          padding: const EdgeInsets.all(AppSpace.s4),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: t.shadowRaised,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  bar(42, 42),
                  const SizedBox(width: AppSpace.s3),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(120),
                      const SizedBox(height: AppSpace.s1),
                      bar(80),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s3),
              bar(double.infinity),
              const SizedBox(height: AppSpace.s1),
              bar(200),
            ],
          ),
        ),
      ),
    );
  }
}

/// A post's photo, full screen, pinch to zoom.
/// [semanticLabel] is the photo's description, or who shared it.
Future<void> showPhotoViewer(
  BuildContext context,
  String url, {
  required String semanticLabel,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (context) => Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            child: Center(
              child: Image.network(
                url,
                fit: BoxFit.contain,
                semanticLabel: semanticLabel,
              ),
            ),
          ),
        ),
        SafeArea(
          child: IconButton(
            tooltip: 'Close',
            color: Colors.white,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    ),
  );
}

/// Below the last post while more exist: a spinner, or an inline error with a
/// retry.
///
/// The list only builds the footer once it is close to the screen, so the
/// footer asks for the next page when it first appears. That works whether
/// the user scrolled to it or the first page was too short to scroll at all.
/// A failed page waits for the retry button instead of trying again by itself.
class _PageFooter extends StatefulWidget {
  const _PageFooter({required this.state, required this.onLoadMore});

  final PostListState state;
  final Future<void> Function() onLoadMore;

  @override
  State<_PageFooter> createState() => _PageFooterState();
}

class _PageFooterState extends State<_PageFooter> {
  @override
  void initState() {
    super.initState();
    if (widget.state.loadMoreFailure == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onLoadMore();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final failure = widget.state.loadMoreFailure;
    if (failure != null) {
      return Column(
        children: [
          Text(
            failure.message,
            style: AppText.meta.copyWith(color: t.muted),
            textAlign: TextAlign.center,
          ),
          AppButton.ghost(label: 'Try again', onPressed: widget.onLoadMore),
        ],
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpace.s3),
      child: LoadingView(),
    );
  }
}
