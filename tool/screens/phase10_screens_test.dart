@Tags(['screens'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/app/app.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/people/presentation/qr_screens.dart';
import 'package:the_network_app/features/settings/domain/app_settings.dart';

import '../../test/goldens/golden_harness.dart';
import '../../test/helpers.dart';

/// Writes the Phase 10 (Familiar rebrand) screenshots to
/// `docs/phase-10-screens/`: the screens whose copy changed.
///
/// Not part of `flutter test` (it lives outside `test/`): the real screens
/// read the wall clock, so these are pictures for people, not regression
/// checks. Regenerate with:
///
///     flutter test tool/screens/phase10_screens_test.dart --update-goldens
///
/// The whole app runs on the mock backend, as a signed-in demo student.
void main() {
  setUpAll(loadAppFonts);

  const themes = <(ColorPalette, ThemeMode)>[
    (ColorPalette.violet, ThemeMode.light),
    (ColorPalette.violet, ThemeMode.dark),
  ];
  const scales = [1.0, 2.0];
  // An iPhone 14/15-sized screen at the design's 390 reference width.
  const screen = Size(390, 844);

  late MockBackend backend;

  setUp(() => backend = createBackend(now: DateTime(2026, 11, 16, 12)));

  /// The sign-in shot runs on a signed-out backend.
  var signedOut = false;

  Future<void> pumpApp(
    WidgetTester tester,
    (ColorPalette, ThemeMode) theme,
    double scale,
  ) async {
    tester.view
      ..physicalSize = screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.platformBrightnessTestValue =
        theme.$2 == ThemeMode.dark ? Brightness.dark : Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    if (signedOut) backend.currentUserId = null;
    backend.settings = AppSettings(palette: theme.$1, themeMode: theme.$2);
    await tester.pumpWidget(
      TheNetworkApp(dependencies: AppDependencies.mock(backend: backend)),
    );
    await tester.pumpAndSettle();
  }

  BuildContext top(WidgetTester tester) =>
      tester.element(find.byType(Scaffold).last);

  Future<void> go(WidgetTester tester, String location) async {
    GoRouter.of(top(tester)).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> push(WidgetTester tester, String location) async {
    unawaited(GoRouter.of(top(tester)).push(location));
    await tester.pumpAndSettle();
  }

  String name((ColorPalette, ThemeMode) theme) =>
      '${theme.$1.name}_${theme.$2.name}';

  /// Shoots the screen as it is now. Overflow and other build errors are
  /// recorded, not swallowed: a shot with an error fails its test.
  Future<void> shoot(
    WidgetTester tester,
    String screenName,
    (ColorPalette, ThemeMode) theme,
    double scale,
  ) async {
    await expectLater(
      find.byType(TheNetworkApp),
      matchesGoldenFile(
        '../../docs/phase-10-screens/'
        '${screenName}_${name(theme)}${scale > 1 ? '_x2' : ''}.png',
      ),
    );
    expect(tester.takeException(), isNull, reason: screenName);
  }

  final shots = <String, Future<void> Function(WidgetTester tester)>{
    'home': (tester) async {},
    'people': (tester) => go(tester, Routes.people),
    'chat_favourites': (tester) async {
      await go(tester, Routes.chat);
      await tester.tap(find.text(ChatTab.favourites.label).first);
      await tester.pumpAndSettle();
    },
    'create': (tester) => push(tester, Routes.create),
    'qr_sheet': (tester) async {
      await go(tester, Routes.me);
      unawaited(showQrSheet(top(tester)));
      await tester.pumpAndSettle();
    },
    'qr_my_code': (tester) => push(tester, Routes.myCode),
    'week': (tester) => go(tester, Routes.peopleWeekFirst),
  };

  for (final theme in themes) {
    for (final scale in scales) {
      testWidgets('sign_in ${name(theme)} x$scale', (tester) async {
        signedOut = true;
        addTearDown(() => signedOut = false);
        await withRealShadows(() async {
          await pumpApp(tester, theme, scale);
          await shoot(tester, 'sign_in', theme, scale);
        });
      });
    }
  }

  for (final theme in themes) {
    for (final scale in scales) {
      group('${name(theme)} x$scale', () {
        for (final shot in shots.entries) {
          testWidgets(shot.key, (tester) async {
            await withRealShadows(() async {
              await pumpApp(tester, theme, scale);
              await shot.value(tester);
              await shoot(tester, shot.key, theme, scale);
            });
          });
        }
      });
    }
  }
}
