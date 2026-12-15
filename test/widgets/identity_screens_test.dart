import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/app/app.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';

import '../helpers.dart';

/// Phase 1 exit criteria, through the real app on the mock backend.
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

  testWidgets('the palette switch restyles the whole app live', (tester) async {
    await pumpApp(tester);
    Color accent() =>
        Theme.of(anyContext(tester)).extension<AppColors>()!.accent;
    expect(accent(), AppColors.violetLight.accent);

    await go(tester, Routes.settings);
    await tester.tap(find.bySemanticsLabel('Ocean palette'));
    await tester.pumpAndSettle();

    expect(accent(), AppColors.oceanLight.accent);
    // Saved too, so it survives a restart.
    expect(backend.settings.palette, ColorPalette.ocean);

    // Back on Home the new palette is still in force.
    GoRouter.of(anyContext(tester)).pop();
    await tester.pumpAndSettle();
    expect(accent(), AppColors.oceanLight.accent);
  });

  testWidgets('your incomplete profile shows the checklist', (tester) async {
    await pumpApp(tester);
    await go(tester, Routes.user(demoUserId));
    expect(find.byKey(const Key('profile-checklist')), findsOneWidget);
    expect(find.text("Help people know it's you"), findsOneWidget);
    expect(find.textContaining(RegExp(r'^[0-4] of 5$')), findsOneWidget);
    // Your own profile has the Likes tab.
    expect(find.text('Likes'), findsOneWidget);
  });

  testWidgets('"Join your intake and clubs" opens Chat on the Groups tab', (
    tester,
  ) async {
    // Not in any club yet, so the item is still to do.
    for (final club in backend.clubs.clubs) {
      club.members.remove(demoUserId);
    }
    await pumpApp(tester);
    await go(tester, Routes.user(demoUserId));
    final item = find.text('Join your intake and clubs');
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
    final groups = tester.widget<SegmentedTabs>(find.byType(SegmentedTabs));
    expect(groups.labels[groups.selected], 'Groups');
  });

  testWidgets('a complete profile has no checklist and shows the venture', (
    tester,
  ) async {
    final me = backend.users[demoUserId]!;
    backend.saveUser(
      me.copyWith(
        photoUrl: 'https://example.com/me.webp',
        venture: () => const ProfileVenture(
          name: 'Kora',
          oneLiner: 'Savings for students',
          stage: VentureStage.pilot,
          lookingFor: 'a designer',
        ),
      ),
    );
    backend.checklistDone.add(demoUserId);
    await pumpApp(tester);
    await go(tester, Routes.user(demoUserId));
    expect(find.byKey(const Key('profile-checklist')), findsNothing);
    expect(find.byKey(const Key('profile-venture')), findsOneWidget);
    expect(find.text('Kora'), findsOneWidget);
    expect(find.text('Pilot'), findsOneWidget);
  });

  testWidgets("someone else's profile: no Likes tab, and Block closes it", (
    tester,
  ) async {
    await pumpApp(tester);
    await go(tester, Routes.user('u_maria'));
    expect(find.text('Likes'), findsNothing);
    expect(find.byKey(const Key('profile-shared-context')), findsOneWidget);
    expect(find.byKey(const Key('profile-checklist')), findsNothing);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(find.text('Block @maria_hope?'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, 'Block'));
    await tester.pumpAndSettle();

    expect(find.text('Blocked @maria_hope'), findsOneWidget);
    expect(backend.blocked[demoUserId], ['u_maria']);
    expect(find.byKey(const Key('profile-shared-context')), findsNothing);
  });

  testWidgets('Blocked accounts lists them and unblocks', (tester) async {
    backend.blocked[demoUserId] = ['u_kenny'];
    await pumpApp(tester);
    await go(tester, Routes.blockedAccounts);
    expect(find.text('@kenny_larry'), findsOneWidget);
    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, 'Unblock').last);
    await tester.pumpAndSettle();
    expect(find.text('@kenny_larry'), findsNothing);
    expect(find.text('You haven’t blocked anyone.'), findsOneWidget);
  });

  testWidgets('privacy switches save to the account', (tester) async {
    await pumpApp(tester);
    await go(tester, Routes.settings);
    await tester.tap(find.byKey(const Key('discovery-switch')));
    await tester.pumpAndSettle();
    expect(backend.settings.discoveryOn, isFalse);
  });
}
