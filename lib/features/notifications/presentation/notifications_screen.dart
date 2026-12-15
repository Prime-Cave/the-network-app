import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/notifications/domain/notification_presentation.dart';
import 'package:the_network_app/features/notifications/presentation/notifications_cubit.dart';

/// The signed-in user's notifications, grouped by day.
///
/// Expects a [NotificationsCubit] to be provided above it.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Notifications'),
            Expanded(
              child: BlocBuilder<NotificationsCubit, NotificationsState>(
                builder: (context, state) {
                  final cubit = context.read<NotificationsCubit>();
                  switch (state.status) {
                    case NotificationsStatus.loading:
                      return const LoadingView();
                    case NotificationsStatus.failure:
                      return ErrorView(
                        message:
                            state.failure?.message ??
                            "Your notifications didn't load. Check your connection and try again.",
                        onRetry: cubit.load,
                      );
                    case NotificationsStatus.loaded:
                      if (state.items.isEmpty) {
                        return ListView(
                          children: const [
                            Padding(
                              padding: EdgeInsets.all(AppSpace.s4),
                              child: EmptyState(
                                key: Key('notifications-empty'),
                                message: "You're all caught up.",
                              ),
                            ),
                          ],
                        );
                      }
                      return RefreshIndicator(
                        onRefresh: cubit.load,
                        child: _NotificationList(state: state, cubit: cubit),
                      );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationList extends StatelessWidget {
  const _NotificationList({required this.state, required this.cubit});

  final NotificationsState state;
  final NotificationsCubit cubit;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final sections = groupNotifications(state.items, now: now);
    final isModerator = _isModerator(context);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        for (final section in sections) ...[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s4,
              vertical: AppSpace.s2,
            ),
            child: Semantics(
              header: true,
              child: Text(
                section.bucket.label,
                style: context.textStyles.labelLarge,
              ),
            ),
          ),
          for (final item in section.items)
            _NotificationTile(
              notification: item,
              now: now,
              onTap: switch (notificationTarget(
                item,
                isModerator: isModerator,
              )) {
                final String target? => () {
                  cubit.opened(item);
                  context.push(target);
                },
                null => null,
              },
            ),
        ],
        _ListFooter(state: state, onLoadMore: cubit.loadMore),
      ],
    );
  }
}

/// One notification. Unread ones get a tinted background, whatever their
/// type; tapping one opens what it's about.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.now,
    required this.onTap,
  });

  final AppNotification notification;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final actorId = notification.actorId;
    final actorName = notification.actorName;

    final message = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: notificationMessage(notification)),
          const TextSpan(text: ' '),
          TextSpan(
            text: formatRelativeTime(notification.createdAt, now: now),
            style: text.bodyMedium?.copyWith(color: colors.outline),
          ),
        ],
      ),
      style: text.labelLarge,
    );

    final leading = actorId != null && actorName != null
        ? ExcludeSemantics(
            child: TiltedAvatar(userId: actorId, name: actorName, size: 42),
          )
        : Container(
            width: 42,
            height: 42,
            decoration: ShapeDecoration(
              color: context.tokens.sunk,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(
                  42 * AppRadius.avatarFraction,
                ),
              ),
            ),
            child: Icon(
              _iconFor(notification.type),
              size: 20,
              color: context.tokens.muted,
            ),
          );

    return Semantics(
      label: notification.isRead ? null : 'Unread',
      button: onTap != null,
      child: Material(
        color: notification.isRead
            ? Colors.transparent
            : context.tokens.accentSoft,
        child: InkWell(
          key: Key('notification-${notification.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s4,
              vertical: AppSpace.s4,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leading,
                const SizedBox(width: AppSpace.s2),
                Expanded(child: message),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

IconData _iconFor(NotificationType type) => switch (type) {
  NotificationType.like => Icons.favorite_border_rounded,
  NotificationType.comment => Icons.mode_comment_outlined,
  NotificationType.eventReminder => Icons.event_outlined,
  NotificationType.postResult => Icons.article_outlined,
  NotificationType.feedbackStatus => Icons.feedback_outlined,
  NotificationType.reportResolved ||
  NotificationType.moderationNotice ||
  NotificationType.moderationAlert => Icons.shield_outlined,
  NotificationType.message ||
  NotificationType.mention ||
  NotificationType.messageRequest ||
  NotificationType.introAccepted => Icons.chat_bubble_outline_rounded,
  NotificationType.newFollower ||
  NotificationType.unknown => Icons.notifications_none_rounded,
};

/// "View More", its spinner, or an inline error with a retry. Renders nothing
/// once every page has loaded.
class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.state, required this.onLoadMore});

  final NotificationsState state;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final failure = state.loadMoreFailure;
    final Widget child;

    if (state.isLoadingMore) {
      child = const LoadingView();
    } else if (failure != null) {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            failure.message,
            style: context.textStyles.bodyMedium,
            textAlign: TextAlign.center,
          ),
          AppButton.ghost(label: 'Try again', onPressed: onLoadMore),
        ],
      );
    } else if (state.hasMore) {
      child = AppButton.ghost(label: 'Show more', onPressed: onLoadMore);
    } else {
      return const SizedBox(height: AppSpace.s6);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s4,
        vertical: AppSpace.s6,
      ),
      child: Center(child: child),
    );
  }
}

bool _isModerator(BuildContext context) {
  try {
    return context.read<AuthCubit>().state.userOrNull?.isModerator ?? false;
  } catch (_) {
    return false;
  }
}
