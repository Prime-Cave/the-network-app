import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';
import 'package:the_network_app/features/notifications/presentation/unread_cubit.dart';

/// The bell on Home, with a dot while anything is unread (spec F15).
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    NotificationRepository? repository;
    try {
      repository = context.read<NotificationRepository>();
    } catch (_) {
      repository = null;
    }
    if (repository == null) {
      return const _Bell(count: 0, onReturn: null);
    }
    return BlocProvider(
      create: (_) => UnreadNotificationsCubit(repository!)..refresh(),
      child: BlocBuilder<UnreadNotificationsCubit, int>(
        builder: (context, count) => _Bell(
          count: count,
          onReturn: context.read<UnreadNotificationsCubit>(),
        ),
      ),
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.count, required this.onReturn});

  final int count;
  final UnreadNotificationsCubit? onReturn;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('home-notifications'),
      onPressed: () async {
        onReturn?.clear();
        await context.push(Routes.notifications);
        await onReturn?.refresh();
      },
      tooltip: count > 0 ? 'Notifications, $count unread' : 'Notifications',
      icon: Badge(
        key: const Key('notifications-dot'),
        isLabelVisible: count > 0,
        smallSize: 8,
        // Accent, not warm: warm dots fall to 1.4-2.1:1 on light themes.
        backgroundColor: context.tokens.accent,
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
