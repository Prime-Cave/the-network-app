import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/app/app.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/profile/presentation/profile_screen.dart';

import '../helpers.dart';

/// Phase 7 (notifications, F15) through the real app on the mock backend.
void main() {
  late MockBackend backend;

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1000, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TheNetworkApp(dependencies: AppDependencies.mock(backend: backend)),
    );
    await tester.pumpAndSettle();
  }

  BuildContext anyContext(WidgetTester tester) =>
      tester.element(find.byType(Scaffold).last);

  Future<void> go(WidgetTester tester, String location) async {
    unawaited(GoRouter.of(anyContext(tester)).push(location));
    await tester.pumpAndSettle();
  }

  setUp(() => backend = createBackend());

  bool dotShowing(WidgetTester tester) => tester
      .widget<Badge>(find.byKey(const Key('notifications-dot')))
      .isLabelVisible;

  testWidgets(
    'the bell has a dot while anything is unread; opening clears it',
    (tester) async {
      await pumpApp(tester);
      expect(dotShowing(tester), isTrue);
      expect(find.byTooltip('Notifications, 2 unread'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home-notifications')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Shola followed you.'), findsOneWidget);
      expect(
        find.textContaining('Kenny and 4 others liked your post.'),
        findsOneWidget,
      );

      GoRouter.of(anyContext(tester)).pop();
      await tester.pumpAndSettle();
      expect(dotShowing(tester), isFalse);
      expect(backend.notifications[demoUserId]!.every((n) => n.isRead), isTrue);
    },
  );

  testWidgets('tapping a notification opens what it is about', (tester) async {
    await pumpApp(tester);
    await go(tester, Routes.notifications);
    await tester.tap(find.byKey(const Key('notification-n_2')));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w is ProfileScreen && w.userId == 'u_shola',
      ),
      findsOneWidget,
    );
    expect(backend.analyticsSink.sent, isEmpty); // batched, not sent yet
  });

  testWidgets('an empty list says you are all caught up', (tester) async {
    backend.notifications[demoUserId] = [];
    await pumpApp(tester);
    expect(dotShowing(tester), isFalse);
    await go(tester, Routes.notifications);
    expect(find.text("You're all caught up."), findsOneWidget);
    expect(find.byKey(const Key('notifications-empty')), findsOneWidget);
  });

  testWidgets('Settings: a switch per type and quiet hours', (tester) async {
    await pumpApp(tester);
    await go(tester, Routes.settings);
    for (final type in NotificationType.switchable) {
      await tester.scrollUntilVisible(
        find.byKey(Key('settings-notify-${type.api}')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(type.settingLabel), findsOneWidget);
    }
    final likes = find.byKey(const Key('settings-notify-like'));
    await tester.ensureVisible(likes);
    await tester.tap(likes);
    await tester.pumpAndSettle();
    final quiet = find.byKey(const Key('settings-quiet-hours'));
    await tester.scrollUntilVisible(
      quiet,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quiet hours (22:00–07:00)'), findsOneWidget);
    await tester.tap(quiet);
    await tester.pumpAndSettle();
    final saved = backend.settings.notificationPrefs;
    expect(saved.isOn(NotificationType.like), isFalse);
    expect(saved.quietHoursOn, isFalse);
  });
}
