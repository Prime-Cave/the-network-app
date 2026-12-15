import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/features/notifications/data/live_notification_repository.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/notifications/domain/notification_presentation.dart';

AppNotification _notification(
  String id,
  DateTime createdAt, {
  NotificationType type = NotificationType.newFollower,
  Map<String, Object?> payload = const {
    'userId': 'u_kenny',
    'firstName': 'Kenny',
  },
}) {
  return AppNotification(
    id: id,
    type: type,
    payload: payload,
    createdAt: createdAt,
  );
}

void main() {
  final now = DateTime(2026, 11, 11, 9);

  group('bucketFor', () {
    test('goes by calendar day, not by hours elapsed', () {
      // Nine hours ago, but on the previous calendar day.
      expect(
        bucketFor(DateTime(2026, 11, 10, 23, 59), now: now),
        NotificationBucket.yesterday,
      );
      expect(
        bucketFor(DateTime(2026, 11, 11, 0, 5), now: now),
        NotificationBucket.today,
      );
    });

    test('puts two to seven days ago in "Last 7 days"', () {
      expect(
        bucketFor(DateTime(2026, 11, 9, 22), now: now),
        NotificationBucket.lastSevenDays,
      );
      // Regression: the old screen listed "3 days ago" under "Yesterday".
      expect(
        bucketFor(DateTime(2026, 11, 8), now: now),
        NotificationBucket.lastSevenDays,
      );
      expect(
        bucketFor(DateTime(2026, 11, 4), now: now),
        NotificationBucket.lastSevenDays,
      );
    });

    test('puts anything older in "Earlier"', () {
      expect(
        bucketFor(DateTime(2026, 11, 3), now: now),
        NotificationBucket.earlier,
      );
    });

    test('treats a future timestamp as today', () {
      expect(
        bucketFor(DateTime(2026, 11, 12), now: now),
        NotificationBucket.today,
      );
    });
  });

  group('groupNotifications', () {
    test('orders sections and items newest first', () {
      final sections = groupNotifications([
        _notification('old', DateTime(2026, 10, 1)),
        _notification('today-early', DateTime(2026, 11, 11, 1)),
        _notification('week', DateTime(2026, 11, 8)),
        _notification('today-late', DateTime(2026, 11, 11, 8)),
      ], now: now);

      expect(sections.map((s) => s.bucket), [
        NotificationBucket.today,
        NotificationBucket.lastSevenDays,
        NotificationBucket.earlier,
      ]);
      expect(sections.first.items.map((n) => n.id), [
        'today-late',
        'today-early',
      ]);
    });

    test('leaves out sections that have no items', () {
      // Regression: the old screen showed an empty "Last 7 days" header.
      final sections = groupNotifications([
        _notification('a', DateTime(2026, 11, 11, 8)),
      ], now: now);

      expect(sections, hasLength(1));
      expect(sections.single.bucket, NotificationBucket.today);
    });

    test('returns no sections for no notifications', () {
      expect(groupNotifications(const [], now: now), isEmpty);
    });
  });

  group('notificationMessage (spec F15)', () {
    String say(NotificationType type, Map<String, Object?> payload) =>
        notificationMessage(
          _notification('a', now, type: type, payload: payload),
        );

    test('names the person for follows, replies, requests and mentions', () {
      expect(
        notificationMessage(_notification('a', now)),
        'Kenny followed you.',
      );
      const kenny = {'userId': 'u_kenny', 'firstName': 'Kenny'};
      expect(
        say(NotificationType.introAccepted, kenny),
        'Kenny replied to your hi.',
      );
      expect(
        say(NotificationType.messageRequest, kenny),
        'Kenny wants to say hi.',
      );
      expect(
        say(NotificationType.mention, {...kenny, 'groupName': 'Chess club'}),
        'Kenny mentioned you in Chess club.',
      );
      expect(
        say(NotificationType.newFollower, const {}),
        'Someone followed you.',
      );
    });

    test('batches likes: "Kenny and 4 others liked your post"', () {
      Map<String, Object?> likes(int count) => {
        'postId': 'p_1',
        'count': count,
        'likers': [
          {'id': 'u_kenny', 'firstName': 'Kenny'},
        ],
      };
      expect(say(NotificationType.like, likes(1)), 'Kenny liked your post.');
      expect(
        say(NotificationType.like, likes(2)),
        'Kenny and 1 other liked your post.',
      );
      expect(
        say(NotificationType.like, likes(5)),
        'Kenny and 4 others liked your post.',
      );
    });

    test('post results, event reminders and server-written notices', () {
      expect(
        say(NotificationType.postResult, const {'result': 'approved'}),
        'Your post was approved and is now live.',
      );
      expect(
        say(NotificationType.postResult, const {'result': 'removed'}),
        contains('community rules'),
      );
      final startsAt = DateTime(2026, 11, 11, 18, 30);
      expect(
        say(NotificationType.eventReminder, {
          'title': 'Debate night',
          'place': 'Hall A',
          'startsAt': startsAt.toUtc().toIso8601String(),
        }),
        'Debate night starts at 18:30, Hall A.',
      );
      expect(
        say(NotificationType.feedbackStatus, const {
          'message': "Thanks to you, we're building this.",
        }),
        "Thanks to you, we're building this.",
      );
      expect(say(NotificationType.unknown, const {}), 'You have an update.');
    });
  });

  group('notificationTarget', () {
    AppNotification of(NotificationType type, Map<String, Object?> payload) =>
        _notification('a', now, type: type, payload: payload);

    test('opens the profile, chat or requests it is about', () {
      expect(
        notificationTarget(
          of(NotificationType.newFollower, const {'userId': 'u_kenny'}),
          isModerator: false,
        ),
        Routes.user('u_kenny'),
      );
      for (final type in [
        NotificationType.introAccepted,
        NotificationType.message,
        NotificationType.mention,
      ]) {
        expect(
          notificationTarget(
            of(type, const {'conversationId': 'c_1'}),
            isModerator: false,
          ),
          Routes.conversation('c_1'),
        );
      }
      expect(
        notificationTarget(
          of(NotificationType.messageRequest, const {}),
          isModerator: false,
        ),
        Routes.messageRequests,
      );
      expect(
        notificationTarget(
          of(NotificationType.like, const {}),
          isModerator: false,
        ),
        Routes.me,
      );
    });

    test('moderation alerts open moderation for moderators only', () {
      final alert = of(NotificationType.moderationAlert, const {'kind': 'sla'});
      expect(notificationTarget(alert, isModerator: true), Routes.moderation);
      expect(notificationTarget(alert, isModerator: false), isNull);
      expect(
        notificationTarget(
          of(NotificationType.feedbackStatus, const {'message': 'x'}),
          isModerator: false,
        ),
        isNull,
      );
    });
  });

  group('JSON and settings', () {
    test('reads the server shape; unknown types still show', () {
      final n = notificationFromJson({
        'id': 'n1',
        'type': 'like',
        'payload': {'postId': 'p_1', 'count': 3},
        'read': true,
        'createdAt': '2026-11-11T07:00:00.000Z',
      });
      expect(n.type, NotificationType.like);
      expect(n.isRead, isTrue);
      expect(n.likeCount, 3);
      expect(n.postId, 'p_1');
      expect(
        notificationFromJson({'id': 'n2', 'type': 'something_new'}).type,
        NotificationType.unknown,
      );
    });

    test('prefs: types default on, round-trip through JSON', () {
      const prefs = NotificationPrefs();
      expect(NotificationType.switchable, hasLength(11));
      expect(NotificationType.switchable.every(prefs.isOn), isTrue);
      final off = prefs
          .withType(NotificationType.like, on: false)
          .withQuietHours(on: false);
      final json = off.toJson();
      expect((json['types']! as Map)['like'], isFalse);
      expect((json['types']! as Map)['message'], isTrue);
      expect(json['quietHours'], {
        'on': false,
        'start': '22:00',
        'end': '07:00',
      });
      expect(NotificationPrefs.fromJson(json), off);
      expect(NotificationPrefs.fromJson(null), prefs);
      expect(NotificationType.moderationNotice.canTurnOff, isFalse);
    });
  });
}
