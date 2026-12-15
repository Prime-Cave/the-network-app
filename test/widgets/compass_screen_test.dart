import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/compass/data/mock_compass_repository.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/presentation/compass_cubit.dart';
import 'package:the_network_app/features/compass/presentation/compass_screen.dart';

import '../helpers.dart';

void main() {
  late MockBackend backend;
  Object? createExtra;
  final now = DateTime(2026, 11, 13, 9);

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(800, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget named(String name) => Scaffold(body: Text('route: $name'));
    final router = GoRouter(
      initialLocation: Routes.compass,
      routes: [
        GoRoute(
          path: Routes.compass,
          builder: (context, state) => BlocProvider(
            create: (_) =>
                CompassCubit(MockCompassRepository(backend), clock: () => now)
                  ..load(),
            child: CompassScreen(now: now),
          ),
        ),
        GoRoute(
          path: Routes.directChatPattern,
          builder: (context, state) =>
              named('chat with ${state.pathParameters['userId']}'),
        ),
        GoRoute(
          path: Routes.userPattern,
          builder: (context, state) => named('user'),
        ),
        GoRoute(
          path: Routes.create,
          builder: (context, state) {
            createExtra = state.extra;
            return named('create');
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    backend = createBackend(now: now);
    createExtra = null;
  });

  Future<void> ask(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('compass-input')), text);
    await tester.pump();
    await tester.tap(find.byKey(const Key('compass-send')));
    await tester.pumpAndSettle();
  }

  testWidgets('tagline, starters, and the footer always visible', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text(compassTagline), findsOneWidget);
    expect(find.byKey(const Key('compass-footer')), findsOneWidget);
    expect(find.text(compassFooter), findsOneWidget);
    expect(find.byKey(const Key('compass-starter-0')), findsOneWidget);

    await tester.tap(find.byKey(const Key('compass-starter-1')));
    await tester.pumpAndSettle();
    expect(find.text("What's on this week?"), findsOneWidget);
    expect(find.byKey(const Key('compass-footer')), findsOneWidget);
  });

  testWidgets('Say hi opens a first conversation; nothing is sent', (
    tester,
  ) async {
    await pump(tester);
    final before = backend.chat.messages.length;
    await ask(tester, 'Find people into photography');

    expect(find.byKey(const Key('compass-person-u_shola')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('compass-person-u_shola')),
        matching: find.text('Listed Photography'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('compass-say-hi-u_shola')));
    await tester.pumpAndSettle();

    expect(find.text('route: chat with u_shola'), findsOneWidget);
    expect(backend.chat.messages.length, before);
  });

  testWidgets('Edit and post opens Create with the draft', (tester) async {
    await pump(tester);
    await ask(tester, 'Draft a post about a designer for my app');

    final edit = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('compass-edit-post-'),
    );
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('route: create'), findsOneWidget);
    expect(createExtra, isA<CompassDraft>());
    expect((createExtra! as CompassDraft).text, startsWith('Looking for'));
  });

  testWidgets('crisis language shows who to contact', (tester) async {
    await pump(tester);
    await ask(tester, 'I want to kill myself');
    expect(find.byKey(const Key('compass-support')), findsOneWidget);
  });

  testWidgets('Delete Compass history empties it', (tester) async {
    await pump(tester);
    await ask(tester, 'hello');
    await tester.tap(find.byKey(const Key('compass-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compass-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('compass-starter-0')), findsOneWidget);
    expect(backend.compassHistory[demoUserId], isEmpty);
  });

  testWidgets('every reply has a visible More button with Report', (
    tester,
  ) async {
    await pump(tester);
    await ask(tester, 'Find people into photography');
    final more = find.byWidgetPredicate(
      (w) =>
          w is IconButton &&
          w.tooltip == 'More' &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('compass-reply-more-'),
      skipOffstage: false,
    );
    expect(more, findsWidgets);
    await tester.ensureVisible(more.last);
    await tester.pumpAndSettle();
    expect(tester.getSize(more.last), const Size(44, 44));
    await tester.tap(more.last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compass-reply-report')), findsOneWidget);
  });

  testWidgets('screen readers can report a reply from the actions menu', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await ask(tester, 'Find people into photography');
    final reply = find.byWidgetPredicate(
      (w) =>
          w is GestureDetector &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('compass-reply-'),
    );
    expect(
      tester.getSemantics(reply.last),
      containsSemantics(
        customActions: [const CustomSemanticsAction(label: 'Report')],
      ),
    );
    handle.dispose();
  });
}
