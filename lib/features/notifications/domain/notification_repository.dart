import 'package:the_network_app/features/notifications/domain/app_notification.dart';

/// The signed-in student's notifications (spec F15).
///
/// Every method throws a `Failure` subtype on error.
abstract interface class NotificationRepository {
  /// Newest first. Pass the previous page's `nextCursor` to continue.
  Future<NotificationPage> getNotifications({
    required int limit,
    String? cursor,
  });

  /// How many are unread: the dot on the bell.
  Future<int> unreadCount();

  Future<void> markRead(String id);

  Future<void> markAllRead();
}
