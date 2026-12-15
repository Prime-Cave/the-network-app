import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/events/presentation/event_detail_cubit.dart';
import 'package:the_network_app/features/events/presentation/widgets/event_card.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// One event's page: when and where, who is hosting, going or not, the
/// host's cancel, and the comments.
///
/// Expects an [EventDetailCubit] to be provided above it.
class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<EventDetailCubit, EventDetailState>(
      listenWhen: (previous, current) =>
          (current.actionFailure != null &&
              previous.actionFailure != current.actionFailure) ||
          (current.event != null &&
              current.failure != null &&
              previous.failure != current.failure),
      listener: (context, state) {
        final failure = state.actionFailure ?? state.failure;
        if (failure != null) {
          showAppToast(context, failure.message);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: BlocBuilder<EventDetailCubit, EventDetailState>(
            builder: (context, state) {
              final cubit = context.read<EventDetailCubit>();
              final event = state.event;
              final Widget body;
              if (event != null) {
                body = RefreshIndicator(
                  onRefresh: cubit.load,
                  child: _EventBody(event: event, state: state),
                );
              } else if (state.status == EventDetailStatus.failure) {
                body = ErrorView(
                  message:
                      state.failure?.message ??
                      "This event didn't load. Check your connection and try again.",
                  onRetry: cubit.load,
                );
              } else {
                body = const LoadingView();
              }
              return Column(
                children: [
                  const ScreenHeader(title: 'Event'),
                  Expanded(child: body),
                  if (event != null) _CommentComposer(onSend: cubit.addComment),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EventBody extends StatelessWidget {
  const _EventBody({required this.event, required this.state});

  final Event event;
  final EventDetailState state;

  void _openUser(BuildContext context, UserSummary user) {
    final viewerId = context.read<AuthCubit>().state.userOrNull?.id;
    if (user.id == viewerId) {
      context.go(Routes.me);
    } else {
      context.push(Routes.user(user.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final now = DateTime.now();
    final highlight = eventHighlight(event);
    final cancelled = event.status == EventStatus.cancelled;
    final capacity = event.capacity;
    final spotsLeft = event.spotsLeft;
    final attendance = capacity == null
        ? '${event.attendeeCount} going · No limit'
        : '${event.attendeeCount} of $capacity going'
              '${spotsLeft == null || spotsLeft == 0 ? '' : ' · $spotsLeft left'}';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s6,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EventDateBadge(date: event.startTime, size: 64, muted: cancelled),
            const SizedBox(width: AppSpace.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(event.title, style: text.titleLarge),
                  ),
                  if (highlight != null) ...[
                    const SizedBox(height: AppSpace.s1),
                    EventHighlightPill(label: highlight, isAlert: cancelled),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (cancelled) ...[
          const SizedBox(height: AppSpace.s4),
          _Banner(
            icon: Icons.event_busy_rounded,
            text: event.isHostedByMe
                ? 'You cancelled this event. Everyone sees it as cancelled.'
                : 'The host cancelled this event.',
          ),
        ],
        const SizedBox(height: AppSpace.s4),
        _InfoRow(
          icon: Icons.schedule_rounded,
          text: formatEventTime(event.startTime, event.endTime, now: now),
        ),
        _InfoRow(icon: Icons.place_outlined, text: event.location),
        _InfoRow(icon: Icons.groups_outlined, text: attendance),
        const SizedBox(height: AppSpace.s3),
        _GoingAction(event: event, isCancelling: state.isCancelling),
        const SizedBox(height: AppSpace.s5),
        Text(event.description, style: text.bodyLarge),
        const SizedBox(height: AppSpace.s5),
        _SectionTitle('Host'),
        _UserRow(user: event.host, onTap: () => _openUser(context, event.host)),
        const SizedBox(height: AppSpace.s5),
        _SectionTitle(
          state.comments.isEmpty
              ? 'Comments'
              : 'Comments (${state.comments.length})',
        ),
        if (state.comments.isEmpty)
          Text(
            'No comments yet. Ask the host a question.',
            style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          )
        else
          for (final comment in state.comments)
            _CommentTile(
              comment: comment,
              now: now,
              onOpenAuthor: () => _openUser(context, comment.author),
            ),
      ],
    );
  }
}

/// "I'm going", "Going", "Full", or the host's cancel.
class _GoingAction extends StatelessWidget {
  const _GoingAction({required this.event, required this.isCancelling});

  final Event event;
  final bool isCancelling;

  Future<void> _confirmCancel(BuildContext context) async {
    final cubit = context.read<EventDetailCubit>();
    final confirmed = await showConfirmSheet(
      context,
      title: 'Cancel this event?',
      message: "Everyone will see it as cancelled. This can't be undone.",
      confirmLabel: 'Cancel event',
      destructive: true,
      cancelLabel: 'Keep it',
    );
    if (confirmed) {
      await cubit.cancelEvent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EventDetailCubit>();

    if (event.status == EventStatus.completed) {
      return const _Banner(
        icon: Icons.history_rounded,
        text: 'This event has ended.',
      );
    }
    if (event.status == EventStatus.cancelled) {
      return const SizedBox.shrink();
    }
    if (event.isHostedByMe) {
      return AppButton.quiet(
        icon: Icons.event_busy_rounded,
        label: 'Cancel event',
        destructive: true,
        expand: true,
        loading: isCancelling,
        onPressed: () => _confirmCancel(context),
      );
    }
    if (event.isGoing) {
      return Semantics(
        hint: 'Double tap to give up your place',
        child: AppButton.quiet(
          icon: Icons.check_rounded,
          label: 'Going · Tap to cancel',
          expand: true,
          onPressed: cubit.toggleGoing,
        ),
      );
    }
    if (event.isFull) {
      return const AppButton.primary(
        label: 'Full',
        expand: true,
        onPressed: null,
      );
    }
    return AppButton.primary(
      icon: Icons.event_available_rounded,
      label: "I'm going",
      expand: true,
      onPressed: cubit.toggleGoing,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s1),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.colors.onSurfaceVariant),
          const SizedBox(width: AppSpace.s3),
          Expanded(child: Text(text, style: context.textStyles.bodyMedium)),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.onSurfaceVariant),
          const SizedBox(width: AppSpace.s3),
          Expanded(child: Text(text, style: context.textStyles.bodyMedium)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s2),
      child: Semantics(
        header: true,
        child: Text(title, style: context.textStyles.titleSmall),
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.user, required this.onTap});

  final UserSummary user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;

    return Semantics(
      button: true,
      label: "Open ${user.displayName}'s profile",
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.input),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
          child: Row(
            children: [
              TiltedAvatar(
                userId: user.id,
                name: user.displayName,
                photoUrl: user.photoUrl,
                size: 42,
              ),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.displayName, style: text.titleSmall),
                    Text(
                      '@${user.username}',
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.now,
    required this.onOpenAuthor,
  });

  final EventComment comment;
  final DateTime now;
  final VoidCallback onOpenAuthor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final author = comment.author;
    final when = comment.isPending
        ? 'Sending…'
        : formatRelativeTime(comment.createdAt, now: now);

    return Opacity(
      opacity: comment.isPending ? 0.6 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              onPressed: onOpenAuthor,
              tooltip: "Open ${author.displayName}'s profile",
              padding: EdgeInsets.zero,
              icon: TiltedAvatar(
                userId: author.id,
                name: author.displayName,
                photoUrl: author.photoUrl,
                size: 28,
                raised: false,
              ),
            ),
            const SizedBox(width: AppSpace.s2),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.s2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: comment.isMine ? 'You' : author.displayName,
                            style: text.labelLarge,
                          ),
                          TextSpan(
                            text: ' · $when',
                            style: text.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(comment.content, style: text.bodyMedium),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The comment box at the bottom of an event.
class _CommentComposer extends StatefulWidget {
  const _CommentComposer({required this.onSend});

  /// Resolves to whether the comment was posted.
  final Future<bool> Function(String content) onSend;

  @override
  State<_CommentComposer> createState() => _CommentComposerState();
}

class _CommentComposerState extends State<_CommentComposer> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text;
    if (text.trim().isEmpty) {
      return;
    }
    // Cleared straight away, like the comment appearing in the list, and
    // put back if it could not be posted.
    _controller.clear();
    final posted = await widget.onSend(text);
    if (!posted && mounted && _controller.text.isEmpty) {
      _controller.text = text;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Material(
      color: colors.surface,
      shape: Border(top: BorderSide(color: colors.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s4,
          AppSpace.s2,
          AppSpace.s2,
          AppSpace.s2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(
                    AppConfig.eventCommentMaxLength,
                  ),
                ],
                decoration: appInputDecoration(
                  context,
                  hintText: 'Add a comment',
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s1),
            ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, value, _) {
                return IconButton.filled(
                  onPressed: value.text.trim().isEmpty ? null : _send,
                  tooltip: 'Post comment',
                  icon: const Icon(Icons.arrow_upward_rounded),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
