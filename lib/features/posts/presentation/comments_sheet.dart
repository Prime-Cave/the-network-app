import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_menu_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_comment.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/posts/presentation/comments_cubit.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/presentation/report_sheet.dart';

/// Opens a post's public comments in a sheet.
Future<void> showCommentsSheet(
  BuildContext context,
  Post post, {
  String? universityName,
  DateTime? now,
}) {
  final cubit = CommentsCubit(
    posts: context.read<PostRepository>(),
    postId: post.id,
    commentsOff: post.commentsOff,
    commentCount: post.commentCount,
  )..load();
  return showAppSheet<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: CommentsSheet(
        post: post,
        universityName: universityName,
        now: now,
      ),
    ),
  ).whenComplete(cubit.close);
}

/// The list of comments, oldest first, with a field to add one at the
/// bottom (or a note when the author turned comments off).
class CommentsSheet extends StatefulWidget {
  const CommentsSheet({
    super.key,
    required this.post,
    this.universityName,
    this.now,
  });

  final Post post;
  final String? universityName;
  final DateTime? now;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(CommentsCubit cubit) async {
    final sent = await cubit.send(_text.text);
    if (sent) _text.clear();
  }

  Future<void> _onMenu(
    CommentsCubit cubit,
    PostComment comment,
    _CommentAction action,
  ) async {
    switch (action) {
      case _CommentAction.delete:
        final confirmed = await showConfirmSheet(
          context,
          title: 'Delete this comment?',
          message: 'It goes for everyone.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!confirmed) return;
        final deleted = await cubit.delete(comment.id);
        if (deleted && mounted) showAppToast(context, 'Comment deleted');
      case _CommentAction.report:
        final receipt = await showReportSheet(
          context,
          target: ReportTarget.comment,
          targetId: comment.id,
          ownerUsername: comment.author.username,
          universityName: widget.universityName,
        );
        if (receipt != null) cubit.hide(comment.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<CommentsCubit>();
    final height = MediaQuery.sizeOf(context).height * 0.8;
    return BlocBuilder<CommentsCubit, CommentsState>(
      builder: (context, state) {
        final count = state.commentCount;
        return SizedBox(
          height: height,
          child: AppSheetBodyFlex(
            title: count == 0
                ? 'Comments'
                : 'Comments · ${formatCompactCount(count)}',
            body: switch (state.status) {
              CommentsStatus.loading => const LoadingView(),
              CommentsStatus.failure => ErrorView(
                message:
                    state.failure?.message ??
                    "Comments didn't load. Check your connection and try again.",
                onRetry: cubit.load,
              ),
              CommentsStatus.ready when state.items.isEmpty => Center(
                child: Text(
                  state.commentsOff
                      ? 'No comments.'
                      : 'No comments yet. Say something kind.',
                  key: const Key('comments-empty'),
                  style: AppText.body.copyWith(color: t.muted),
                  textAlign: TextAlign.center,
                ),
              ),
              CommentsStatus.ready => ListView.separated(
                key: const Key('comments-list'),
                itemCount: state.items.length + (state.hasMore ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s4),
                itemBuilder: (context, i) {
                  if (i == state.items.length) {
                    return Center(
                      child: AppButton.ghost(
                        label: state.loadingMore ? 'Loading…' : 'Show more',
                        onPressed: state.loadingMore ? null : cubit.loadMore,
                      ),
                    );
                  }
                  final comment = state.items[i];
                  return _CommentRow(
                    comment: comment,
                    now: widget.now ?? DateTime.now(),
                    onAction: (a) => _onMenu(cubit, comment, a),
                  );
                },
              ),
            },
            footer: state.commentsOff
                ? Container(
                    key: const Key('comments-off'),
                    padding: const EdgeInsets.all(AppSpace.s3),
                    decoration: BoxDecoration(
                      color: t.sunk,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                    ),
                    child: Text(
                      widget.post.mine
                          ? 'You turned comments off. Turn them back on from '
                                'the ••• menu on your post.'
                          : 'Comments are off for this post. Reply still '
                                'opens a private chat.',
                      style: AppText.meta.copyWith(color: t.muted),
                    ),
                  )
                : _Composer(
                    controller: _text,
                    sending: state.sending,
                    nudge: state.nudge,
                    problem: state.problem,
                    onChanged: (_) => cubit.draftChanged(),
                    onSend: () => _send(cubit),
                  ),
          ),
        );
      },
    );
  }
}

/// Like [AppSheetBody], but the body fills the space between the heading
/// and a footer pinned above the keyboard.
class AppSheetBodyFlex extends StatelessWidget {
  const AppSheetBodyFlex({
    super.key,
    required this.title,
    required this.body,
    required this.footer,
  });

  final String title;
  final Widget body;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: ShapeDecoration(
                color: t.line,
                shape: const StadiumBorder(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(title, style: AppText.heading.copyWith(color: t.text)),
          ),
          const SizedBox(height: 16),
          Expanded(child: body),
          const SizedBox(height: 12),
          footer,
        ],
      ),
    );
  }
}

enum _CommentAction { delete, report }

class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.comment,
    required this.now,
    required this.onAction,
  });

  final PostComment comment;
  final DateTime now;
  final ValueChanged<_CommentAction> onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final author = comment.author;
    final canReport = !comment.mine;
    return Row(
      key: Key('comment-${comment.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: TiltedAvatar(
            userId: author.id,
            name: author.displayName,
            photoUrl: author.photoUrl,
            size: 32,
            tilt: 0,
            raised: false,
          ),
        ),
        const SizedBox(width: AppSpace.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: author.displayName,
                      style: AppText.bodyStrong.copyWith(color: t.text),
                    ),
                    TextSpan(
                      text:
                          '  ${formatRelativeTime(comment.createdAt, now: now)}',
                      style: AppText.meta.copyWith(color: t.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(comment.text, style: AppText.body.copyWith(color: t.text)),
            ],
          ),
        ),
        if (comment.canDelete || canReport)
          AppMenuButton<_CommentAction>(
            key: Key('comment-menu-${comment.id}'),
            tooltip: 'Comment options',
            iconSize: 20,
            onSelected: onAction,
            items: [
              if (comment.canDelete)
                const AppMenuItem(
                  value: _CommentAction.delete,
                  label: 'Delete comment',
                ),
              if (canReport)
                const AppMenuItem(
                  value: _CommentAction.report,
                  label: 'Report',
                ),
            ],
          ),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.nudge,
    required this.problem,
    required this.onChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final String? nudge;
  final String? problem;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final nudge = this.nudge;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (nudge != null) ...[
          Container(
            key: const Key('comment-nudge'),
            padding: const EdgeInsets.all(AppSpace.s3),
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Text(nudge, style: AppText.meta.copyWith(color: t.text)),
          ),
          const SizedBox(height: AppSpace.s2),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: const Key('comment-field'),
                controller: controller,
                onChanged: onChanged,
                minLines: 1,
                maxLines: 4,
                maxLength: commentMaxLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: appInputDecoration(
                  context,
                  hintText: 'Add a comment…',
                  errorText: problem,
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s2),
            IconButton.filled(
              key: const Key('comment-send'),
              tooltip: 'Post comment',
              onPressed: sending ? null : onSend,
              style: IconButton.styleFrom(
                backgroundColor: t.accent,
                foregroundColor: t.onAccent,
              ),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ],
        ),
      ],
    );
  }
}
