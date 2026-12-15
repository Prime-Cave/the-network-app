import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';

/// In-memory [NotificationRepository]. The cursor is the index of the next
/// item, encoded as a string.
class MockNotificationRepository implements NotificationRepository {
  MockNotificationRepository(this._backend);

  final MockBackend _backend;

  @override
  Future<NotificationPage> getNotifications({
    required int limit,
    String? cursor,
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();

    final all = [...?_backend.notifications[me.id]]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final requested = int.tryParse(cursor ?? '') ?? 0;
    final start = requested < 0
        ? 0
        : (requested > all.length ? all.length : requested);
    final end = start + limit > all.length ? all.length : start + limit;

    return NotificationPage(
      items: all.sublist(start, end),
      nextCursor: end < all.length ? '$end' : null,
    );
  }

  @override
  Future<int> unreadCount() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    return [...?_backend.notifications[me.id]].where((n) => !n.isRead).length;
  }

  @override
  Future<void> markRead(String id) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final current = _backend.notifications[me.id];
    if (current == null) {
      return;
    }
    _backend.notifications[me.id] = [
      for (final n in current) n.id == id ? n.copyWith(isRead: true) : n,
    ];
  }

  @override
  Future<void> markAllRead() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final current = _backend.notifications[me.id];
    if (current == null) {
      return;
    }
    _backend.notifications[me.id] = [
      for (final notification in current) notification.copyWith(isRead: true),
    ];
  }
}
