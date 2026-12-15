import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:the_network_app/app/app.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';

import '../helpers.dart';

/// Phase 2 exit criteria, through the real app on the mock backend.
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
    GoRouter.of(anyContext(tester)).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> push(WidgetTester tester, String location) async {
    unawaited(GoRouter.of(anyContext(tester)).push(location));
    await tester.pumpAndSettle();
  }

  setUp(() {
    backend = createBackend();
    // Maria shares the demo student's intake, so Find has someone to show.
    backend.users['u_maria'] = backend.users['u_maria']!.copyWith(
      programme: backend.users[demoUserId]!.programme,
    );
  });

  testWidgets('People shows today\'s three, one card at a time', (
    tester,
  ) async {
    await pumpApp(tester);
    await go(tester, Routes.people);
    final total = backend.people.intros.length;
    expect(total, inInclusiveRange(1, 3));
    expect(find.text('1 of $total'), findsOneWidget);
    expect(find.text('Not today'), findsOneWidget);

    for (var i = 0; i < total; i++) {
      await tester.tap(find.text('Not today'));
      await tester.pumpAndSettle();
    }
    expect(
      find.text("That's today's three. Three new people tomorrow."),
      findsOneWidget,
    );
    expect(find.textContaining('Not today for'), findsNWidgets(total));
  });

  testWidgets('swiping right says hi and opens the conversation', (
    tester,
  ) async {
    await pumpApp(tester);
    await go(tester, Routes.people);
    final first = backend.people.intros.first;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(Key('intro-card-${first.id}'))),
    );
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(35, 0));
      await tester.pump();
    }
    await gesture.up();
    // The chat thread keeps polling, so pump rather than settle.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      backend.people.intros.first.state.name,
      'saidHi',
      reason: 'recorded on the server',
    );
  });

  testWidgets('Home shows Meet today; Later folds it into a strip', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byKey(const Key('meet-today')), findsOneWidget);
    expect(find.text('Meet today'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('meet-today')), findsNothing);
    expect(
      find.textContaining('stays in People until tonight'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('meet-today-strip')));
    await tester.pumpAndSettle();
    expect(find.text('1 of ${backend.people.intros.length}'), findsOneWidget);
  });

  testWidgets('Find opens on your intake and searches by name', (tester) async {
    await pumpApp(tester);
    await go(tester, Routes.people);
    await tester.tap(find.byKey(const Key('people-find-bar')));
    await tester.pumpAndSettle();

    expect(find.text('Where did you see them?'), findsOneWidget);
    expect(find.text('BSE · Jan 2026 intake'), findsOneWidget);
    expect(find.byKey(const Key('find-face-u_maria')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('find-search')), 'ken');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-result-u_kenny')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('find-search')), 'zzz');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('No one by that name'), findsOneWidget);
  });

  testWidgets('a failed search says so and can be tried again', (tester) async {
    await pumpApp(tester);
    await push(tester, Routes.peopleFind);

    backend.offline = true;
    await tester.enterText(find.byKey(const Key('find-search')), 'ken');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-try-again')), findsOneWidget);

    backend.offline = false;
    await tester.tap(find.byKey(const Key('find-try-again')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-result-u_kenny')), findsOneWidget);
  });

  testWidgets("Find's Events tab is empty for events you didn't go to", (
    tester,
  ) async {
    // The seed has the demo student at some events; take them off.
    for (final event in backend.events.events) {
      event.attendeeIds.remove(demoUserId);
    }
    await pumpApp(tester);
    await push(tester, Routes.peopleFind);
    await tester.tap(find.text('Events'));
    await tester.pumpAndSettle();
    expect(
      find.text('Events you went to in the last two weeks show up here.'),
      findsOneWidget,
    );
  });

  testWidgets('anyone can create an event from Find → Events', (tester) async {
    await pumpApp(tester);
    await push(tester, Routes.peopleFind);
    await tester.tap(find.text('Events'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('find-create-event')));
    await tester.pumpAndSettle();
    // Create opens with Event chosen, so the event form shows.
    expect(find.byKey(const Key('create-event')), findsOneWidget);
    expect(find.byKey(const Key('create-event-title')), findsOneWidget);
  });

  testWidgets('My code shows a QR and never an email', (tester) async {
    await pumpApp(tester);
    await push(tester, Routes.myCode);
    expect(find.byType(QrImageView), findsOneWidget);
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr, isNotNull);
    expect(find.textContaining('@alustudent.com'), findsNothing);
    expect(find.text('@hita_poppa'), findsOneWidget);
    expect(
      find.text(
        'Have them open Familiar and tap Scan their code. '
        'Turn up your screen brightness.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('an expired code link says so', (tester) async {
    await pumpApp(tester);
    await push(tester, Routes.addByCode('expiredtoken'));
    expect(
      find.text('This code has expired. Ask them to refresh it.'),
      findsOneWidget,
    );
  });

  testWidgets('the QR button on your profile offers your code', (tester) async {
    await pumpApp(tester);
    await go(tester, Routes.me);
    await tester.tap(find.byTooltip('Add someone in person'));
    await tester.pumpAndSettle();
    expect(find.text('Show my code'), findsOneWidget);
    await tester.tap(find.text('Show my code'));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
  });

  testWidgets('the top card reads as one card with skip and say hi actions', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await go(tester, Routes.people);
    final first = backend.people.intros.first;
    final total = backend.people.intros.length;
    final name = backend.users[first.candidateId]!.displayName;
    final card = tester.getSemantics(find.byKey(Key('intro-card-${first.id}')));
    expect(card.label, startsWith('Card 1 of $total, $name, ${first.reason}'));
    // Said once, not again from the card's own text.
    expect(first.reason.allMatches(card.label).length, 1);
    expect(
      card,
      containsSemantics(
        customActions: const [
          CustomSemanticsAction(label: 'Not today'),
          CustomSemanticsAction(label: 'Say hi'),
        ],
      ),
    );
    // The buttons stay for anyone who can't swipe.
    expect(find.text('Not today'), findsOneWidget);
    expect(find.text('Say hi'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('Where are you going: pick an event and a club, then Done', (
    tester,
  ) async {
    backend = createBackend(now: DateTime(2026, 11, 11, 12));
    await pumpApp(tester);
    await push(tester, Routes.peopleWeek);

    expect(find.text('Where are you going this week?'), findsOneWidget);
    expect(
      find.text('Joining a club adds you to its group chat.'),
      findsOneWidget,
    );
    final wasGoing = backend.events
        .require('e_hackathon')
        .attendeeIds
        .contains(MockBackend.demoUserId);
    await tester.tap(find.byKey(const ValueKey('week-event-e_hackathon')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('week-done')));
    await tester.pumpAndSettle();

    expect(
      backend.events
          .require('e_hackathon')
          .attendeeIds
          .contains(MockBackend.demoUserId),
      !wasGoing,
    );
    expect(find.text('Where are you going this week?'), findsNothing);
  });

  testWidgets(
    'after onboarding the week step has no back, and Skip goes Home',
    (tester) async {
      await pumpApp(tester);
      await go(tester, Routes.peopleWeekFirst);

      expect(find.text('Where are you going this week?'), findsOneWidget);
      expect(find.byTooltip('Back'), findsNothing);
      await tester.tap(find.byKey(const Key('week-skip')));
      await tester.pumpAndSettle();

      expect(find.text('Familiar'), findsWidgets);
      expect(find.text('Where are you going this week?'), findsNothing);
    },
  );
}
