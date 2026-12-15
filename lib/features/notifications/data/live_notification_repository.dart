import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';

/// [NotificationRepository] against the API (spec F15). The server pages
/// 30 at a time, so [limit] is a hint only.
class LiveNotificationRepository implements NotificationRepository {
  LiveNotificationRepository(this._api);

  final AuthorizedApi _api;

  @override
  Future<NotificationPage> getNotifications({
    required int limit,
    String? cursor,
  }) async {
    final body = await _api.get(
      '/notifications',
      query: cursor == null ? null : {'cursor': cursor},
    );
    final map = body is Map ? body : const {};
    final items = map['items'] is List ? map['items']! as List : const [];
    return NotificationPage(
      items: [
        for (final item in items)
          if (item is Map) notificationFromJson(item),
      ],
      nextCursor: map['nextCursor'] as String?,
    );
  }

  @override
  Future<int> unreadCount() async {
    final body = await _api.get('/notifications/unread');
    final count = body is Map ? body['count'] : null;
    return count is num ? count.toInt() : 0;
  }

  @override
  Future<void> markRead(String id) =>
      _api.post('/notifications/${Uri.encodeComponent(id)}/read');

  @override
  Future<void> markAllRead() => _api.post('/notifications/read-all');
}

AppNotification notificationFromJson(Map<Object?, Object?> json) {
  final payload = json['payload'];
  return AppNotification(
    id: json['id'] as String? ?? '',
    type: NotificationType.fromApi(json['type']),
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    payload: payload is Map
        ? {for (final e in payload.entries) '${e.key}': e.value}
        : const {},
    isRead: json['read'] as bool? ?? false,
  );
}
