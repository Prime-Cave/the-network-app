import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/notifications/data/mock_notification_repository.dart';
import 'package:the_network_app/features/notifications/presentation/notifications_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late NotificationsCubit cubit;

  // The demo user is seeded with seven notifications, one of them unread.
  const seededCount = 7;
  const pageSize = 5;

  setUp(() {
    backend = createBackend();
    cubit = NotificationsCubit(
      MockNotificationRepository(backend),
      pageSize: pageSize,
    );
    addTearDown(cubit.close);
  });

  test('loads the first page, newest first', () async {
    await cubit.load();

    expect(cubit.state.status, NotificationsStatus.loaded);
    expect(cubit.state.items, hasLength(pageSize));
    expect(cubit.state.items.first.id, 'n_1');
    expect(cubit.state.hasMore, isTrue);
  });

  test('"View More" appends the next page and then runs out', () async {
    await cubit.load();

    await cubit.loadMore();

    expect(cubit.state.items, hasLength(seededCount));
    expect(cubit.state.hasMore, isFalse);

    // Asking again once everything is loaded changes nothing.
    await cubit.loadMore();
    expect(cubit.state.items, hasLength(seededCount));
  });

  test(
    'marks everything read on the server but keeps this visit highlighted',
    () async {
      await cubit.load();
      await settle();

      expect(cubit.state.items.first.isRead, isFalse);
      expect(backend.notifications[demoUserId]!.every((n) => n.isRead), isTrue);
    },
  );

  test('reports a failure when offline, then recovers', () async {
    backend.offline = true;
    await cubit.load();
    expect(cubit.state.status, NotificationsStatus.failure);
    expect(cubit.state.failure, isA<NetworkFailure>());

    backend.offline = false;
    await cubit.load();
    expect(cubit.state.status, NotificationsStatus.loaded);
  });

  test('a failed "View More" keeps the list and can be retried', () async {
    await cubit.load();
    backend.offline = true;

    await cubit.loadMore();

    expect(cubit.state.items, hasLength(pageSize));
    expect(cubit.state.loadMoreFailure, isA<NetworkFailure>());
    expect(cubit.state.hasMore, isTrue);

    backend.offline = false;
    await cubit.loadMore();

    expect(cubit.state.items, hasLength(seededCount));
    expect(cubit.state.loadMoreFailure, isNull);
  });
}
