import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/analytics/analytics_sinks.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/presentation/chat_list_cubit.dart';
import 'package:the_network_app/features/notifications/data/live_notification_repository.dart';
import 'package:the_network_app/features/notifications/data/mock_notification_repository.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/notifications/presentation/notifications_cubit.dart';
import 'package:the_network_app/features/notifications/presentation/unread_cubit.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/people/presentation/intros_cubit.dart';
import 'package:the_network_app/features/settings/data/mock_settings_repository.dart';
import 'package:the_network_app/features/settings/presentation/settings_cubit.dart';

import '../../fake_server.dart';
import '../../helpers.dart';

/// A sink that fails until told otherwise.
class _FlakySink implements AnalyticsSink {
  bool failing = true;
  final List<List<AnalyticsEvent>> batches = [];

  @override
  Future<void> send(List<AnalyticsEvent> events) async {
    if (failing) throw Exception('offline');
    batches.add(events);
  }
}

void main() {
  final now = DateTime(2026, 11, 13, 9);

  group('analytics (spec §8)', () {
    test('batches, keeps only token props, and drops bad names', () async {
      final sink = MemoryAnalyticsSink();
      final analytics = Analytics(sink, clock: () => now);
      addTearDown(analytics.dispose);
      analytics
        ..track('intro_shown')
        ..track('share_sent', {'channel': 'whatsapp', 'note': 'Hi there!'})
        ..track('Bad Name');
      await analytics.flush();
      expect(sink.sent, [
        AnalyticsEvent('intro_shown', const {}, now),
        AnalyticsEvent('share_sent', const {'channel': 'whatsapp'}, now),
      ]);
      expect(analytics.pending, isEmpty);
    });

    test(
      'a failed send keeps events for the next try, in batches of 50',
      () async {
        final sink = _FlakySink();
        final analytics = Analytics(sink, clock: () => now);
        addTearDown(analytics.dispose);
        for (var i = 0; i < 120; i++) {
          analytics.track('qr_shown');
        }
        await analytics.flush();
        expect(analytics.pending, hasLength(120));
        sink.failing = false;
        await analytics.flush();
        expect(sink.batches.map((b) => b.length), [50, 50, 20]);
        expect(analytics.pending, isEmpty);
      },
    );

    test('never holds more than 200 events', () {
      final analytics = Analytics(_FlakySink(), clock: () => now);
      addTearDown(analytics.dispose);
      for (var i = 0; i < 250; i++) {
        analytics.track('qr_shown');
      }
      expect(analytics.pending, hasLength(Analytics.maxBuffered));
    });

    test('sends every 30 seconds on its own', () async {
      final sink = MemoryAnalyticsSink();
      final analytics = Analytics(
        sink,
        interval: const Duration(milliseconds: 10),
      );
      addTearDown(analytics.dispose);
      analytics.track('chat_archived');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(sink.sent.map((e) => e.name), ['chat_archived']);
    });

    test('the live sink posts the batch shape the API takes', () async {
      final server = FakeServer();
      server.routes['POST /analytics/events'] = (_) => ok({'accepted': 1});
      await LiveAnalyticsSink(server.signedIn().api).send([
        AnalyticsEvent('qr_scanned', const {'result': 'found'}, now.toUtc()),
      ]);
      expect(server.sent.single.json, {
        'events': [
          {
            'name': 'qr_scanned',
            'props': {'result': 'found'},
            'at': now.toUtc().toIso8601String(),
          },
        ],
      });
    });
  });

  group('key events are tracked', () {
    late MockBackend backend;
    late MemoryAnalyticsSink sink;
    late Analytics analytics;

    setUp(() {
      backend = createBackend(now: now);
      sink = MemoryAnalyticsSink();
      analytics = Analytics(sink, clock: () => now);
      addTearDown(analytics.dispose);
    });

    Future<List<String>> names() async {
      await analytics.flush();
      return sink.sent.map((e) => e.name).toList();
    }

    test('intros: shown once each, then skipped and said hi', () async {
      final cubit = IntrosCubit(
        MockPeopleRepository(backend),
        analytics: analytics,
      );
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.load();
      final open = cubit.state.intros.where((i) => i.isOpen).toList();
      expect(open.length, greaterThanOrEqualTo(2));
      expect(
        (await names()).where((n) => n == 'intro_shown'),
        hasLength(open.length),
      );
      await cubit.skip(open[0]);
      await cubit.sayHi(open[1]);
      expect(await names(), containsAll(['intro_skipped', 'intro_said_hi']));
    });

    test('chats: favourited and archived', () async {
      final cubit = ChatListCubit(
        MockChatRepository(backend),
        pollInterval: null,
        analytics: analytics,
      );
      addTearDown(cubit.close);
      await cubit.load();
      final id = cubit.state.conversations.first.id;
      await cubit.setFavourite(id, favourite: true);
      await cubit.setFavourite(id, favourite: false);
      await cubit.setArchived(id, archived: true);
      expect(await names(), ['chat_favourited', 'chat_archived']);
    });

    test('opening a notification says which type, nothing else', () async {
      final cubit = NotificationsCubit(
        MockNotificationRepository(backend),
        analytics: analytics,
      );
      addTearDown(cubit.close);
      await cubit.load();
      cubit.opened(cubit.state.items.first);
      await analytics.flush();
      expect(sink.sent.single.name, 'notification_opened');
      expect(sink.sent.single.properties, {'type': 'like'});
    });
  });

  group('the bell (spec F15)', () {
    test(
      'counts unread, clears on open, keeps the count when offline',
      () async {
        final backend = createBackend(now: now);
        final repository = MockNotificationRepository(backend);
        final cubit = UnreadNotificationsCubit(repository);
        addTearDown(cubit.close);
        await cubit.refresh();
        expect(cubit.state, 2);
        backend.offline = true;
        await cubit.refresh();
        expect(cubit.state, 2);
        backend.offline = false;
        await repository.markRead('n_1');
        await cubit.refresh();
        expect(cubit.state, 1);
        cubit.clear();
        expect(cubit.state, 0);
      },
    );

    test('the live repository reads, pages and marks read', () async {
      final server = FakeServer();
      server.routes['GET /notifications'] = (request) => ok({
        'items': [
          {
            'id': 'n1',
            'type': 'new_follower',
            'payload': {'userId': 'u2', 'firstName': 'Ama'},
            'read': false,
            'createdAt': '2026-11-13T07:00:00.000Z',
          },
        ],
        'nextCursor': request.query['cursor'] == null ? 'next' : null,
      });
      server.routes['GET /notifications/unread'] = (_) => ok({'count': 4});
      server.routes['POST /notifications/n1/read'] = (_) => ok({'read': true});
      server.routes['POST /notifications/read-all'] = (_) => ok({'marked': 4});
      final live = LiveNotificationRepository(server.signedIn().api);

      final first = await live.getNotifications(limit: 30);
      expect(first.items.single.type, NotificationType.newFollower);
      expect(first.items.single.actorName, 'Ama');
      expect(first.nextCursor, 'next');
      final second = await live.getNotifications(limit: 30, cursor: 'next');
      expect(second.nextCursor, isNull);
      expect(server.sent[1].query, {'cursor': 'next'});
      expect(await live.unreadCount(), 4);
      await live.markRead('n1');
      await live.markAllRead();
      expect(server.calls.skip(3), [
        'POST /notifications/n1/read',
        'POST /notifications/read-all',
      ]);
    });
  });

  group('settings (spec F15, F16)', () {
    test('per-type switches and quiet hours save to the account', () async {
      final backend = createBackend(now: now);
      final cubit = SettingsCubit(MockSettingsRepository(backend));
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.setNotificationType(NotificationType.like, on: false);
      await cubit.setQuietHours(on: false);
      // Account notices can't be turned off.
      await cubit.setNotificationType(
        NotificationType.moderationNotice,
        on: false,
      );
      final prefs = cubit.state.settings.notificationPrefs;
      expect(prefs.isOn(NotificationType.like), isFalse);
      expect(prefs.isOn(NotificationType.message), isTrue);
      expect(prefs.isOn(NotificationType.moderationNotice), isTrue);
      expect(prefs.quietHoursOn, isFalse);

      final again = SettingsCubit(MockSettingsRepository(backend));
      addTearDown(again.close);
      await again.load();
      expect(again.state.settings.notificationPrefs, prefs);
    });
  });
}
