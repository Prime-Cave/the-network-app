import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/app/app.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';

import '../helpers.dart';

/// Spec §9 accessibility: text scaling to 200% and a label on every
/// icon button, on the main screens of a phone-sized window.
void main() {
  late MockBackend backend;

  Future<void> pumpApp(WidgetTester tester, {double scale = 2}) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      TheNetworkApp(dependencies: AppDependencies.mock(backend: backend)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String location) async {
    final context = tester.element(find.byType(Scaffold).last);
    unawaited(GoRouter.of(context).push(location));
    await tester.pumpAndSettle();
  }

  setUp(() => backend = createBackend());

  const screens = [
    Routes.people,
    Routes.chat,
    Routes.me,
    Routes.settings,
    Routes.notifications,
    Routes.compass,
    Routes.peopleFind,
    Routes.messageRequests,
  ];

  testWidgets('Home at 200% text has no overflow', (tester) async {
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
  });

  for (final screen in screens) {
    testWidgets('$screen at 200% text has no overflow', (tester) async {
      await pumpApp(tester);
      await open(tester, screen);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('every icon button on the main screens has a label', (
    tester,
  ) async {
    await pumpApp(tester, scale: 1);
    for (final screen in ['', ...screens]) {
      if (screen.isNotEmpty) {
        // Go, not push: the tabs are one shell and can't stack.
        GoRouter.of(tester.element(find.byType(Scaffold).last)).go(screen);
        await tester.pumpAndSettle();
      }
      for (final element in find.byType(IconButton).evaluate()) {
        final button = element.widget as IconButton;
        expect(
          button.tooltip,
          isNotNull,
          reason: 'An icon button on ${screen.isEmpty ? 'Home' : screen}',
        );
      }
    }
  });
}
