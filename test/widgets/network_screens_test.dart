import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/clubs/data/mock_club_repository.dart';
import 'package:the_network_app/features/clubs/presentation/club_detail_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/club_detail_screen.dart';
import 'package:the_network_app/features/clubs/presentation/clubs_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/clubs_section.dart';
import 'package:the_network_app/features/events/data/mock_event_repository.dart';
import 'package:the_network_app/features/events/presentation/event_detail_cubit.dart';
import 'package:the_network_app/features/events/presentation/event_detail_screen.dart';
import 'package:the_network_app/features/events/presentation/events_cubit.dart';
import 'package:the_network_app/features/events/presentation/events_section.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/ventures/data/mock_venture_repository.dart';
import 'package:the_network_app/features/ventures/presentation/ventures_cubit.dart';
import 'package:the_network_app/features/ventures/presentation/ventures_section.dart';

import '../helpers.dart';

void main() {
  late MockBackend backend;

  /// [initialLocation] inside a router whose other routes name themselves,
  /// so a test can see where a tap went.
  Future<void> pump(WidgetTester tester, String initialLocation) async {
    tester.view
      ..physicalSize = const Size(800, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthCubit(
      authRepository: MockAuthRepository(backend),
      profileRepository: MockProfileRepository(backend),
    )..setSignedIn(backend.profileFor(demoUserId));
    addTearDown(auth.close);
    final clubs = MockClubRepository(backend);
    final events = MockEventRepository(backend);
    final me = backend.requireUser(demoUserId).toSummary();

    Widget named(String name) => Scaffold(body: Text('route: $name'));

    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: _sections,
          builder: (context, state) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (context) => VenturesCubit(
                  MockVentureRepository(backend),
                  debounce: Duration.zero,
                )..load(),
              ),
              BlocProvider(
                create: (context) =>
                    ClubsCubit(clubs, debounce: Duration.zero)..load(),
              ),
              BlocProvider(create: (context) => EventsCubit(events)..load()),
            ],
            child: const _SectionsHost(),
          ),
        ),
        GoRoute(
          path: Routes.addClub,
          builder: (context, state) => named('add club'),
        ),
        GoRoute(
          path: Routes.clubPattern,
          builder: (context, state) => BlocProvider(
            create: (context) => ClubDetailCubit(
              repository: clubs,
              clubId: state.pathParameters['clubId']!,
            )..load(),
            child: const ClubDetailScreen(),
          ),
        ),
        GoRoute(
          path: Routes.addEvent,
          builder: (context, state) => named('add event'),
        ),
        GoRoute(
          path: Routes.eventPattern,
          builder: (context, state) => BlocProvider(
            create: (context) => EventDetailCubit(
              repository: events,
              eventId: state.pathParameters['eventId']!,
              me: me,
            )..load(),
            child: const EventDetailScreen(),
          ),
        ),
        GoRoute(
          path: Routes.conversationPattern,
          builder: (context, state) =>
              named('chat ${state.pathParameters['conversationId']}'),
        ),
        GoRoute(
          path: Routes.userPattern,
          builder: (context, state) =>
              named('user ${state.pathParameters['userId']}'),
        ),
        GoRoute(
          path: Routes.me,
          builder: (context, state) => named('my profile'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider.value(
        value: auth,
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => backend = createBackend());

  // The Network screen is retired (design audit item 15); its sections are
  // still tested here in a stand-in host until they are removed too.
  group('ventures, clubs and events sections', () {
    testWidgets('has Ventures, Clubs and Events sections', (tester) async {
      await pump(tester, _sections);

      expect(find.text('CampusRide'), findsOneWidget);

      await tester.tap(find.text('Clubs'));
      await tester.pumpAndSettle();
      expect(find.text('Coding Club'), findsOneWidget);
      expect(find.text('Founders Circle'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);

      await tester.tap(find.text('Events'));
      await tester.pumpAndSettle();
      expect(find.text('Spring hackathon kickoff'), findsOneWidget);
      expect(find.text('Full'), findsOneWidget);
      // The "Hosting" filter chip, and the label on Hita's own event.
      expect(find.text('Hosting'), findsNWidgets(2));
    });

    testWidgets('filters clubs to "My clubs"', (tester) async {
      await pump(tester, _sections);
      await tester.tap(find.text('Clubs'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('My clubs'));
      await tester.pumpAndSettle();

      expect(find.text('Coding Club'), findsOneWidget);
      expect(find.text('Debate Society'), findsNothing);
    });

    testWidgets('the add buttons open the forms', (tester) async {
      await pump(tester, _sections);
      await tester.tap(find.text('Clubs'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Start a club'));
      await tester.pumpAndSettle();
      expect(find.text('route: add club'), findsOneWidget);
    });

    testWidgets('offers "Try again" when offline', (tester) async {
      backend.offline = true;
      await pump(tester, _sections);
      await tester.tap(find.text('Events'));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsWidgets);

      backend.offline = false;
      await tester.tap(find.text('Try again').last);
      await tester.pumpAndSettle();
      expect(find.text('Spring hackathon kickoff'), findsOneWidget);
    });
  });

  group('club page', () {
    testWidgets('joining a public club opens its group chat', (tester) async {
      await pump(tester, Routes.club('cl_debate'));

      await tester.tap(find.text('Join club'));
      await tester.pumpAndSettle();
      expect(find.text('Leave'), findsOneWidget);

      await tester.tap(find.text('Group chat'));
      await tester.pumpAndSettle();
      expect(find.text('route: chat k_cl_debate'), findsOneWidget);
    });

    testWidgets('a private club hides announcements until approved', (
      tester,
    ) async {
      await pump(tester, Routes.club('cl_founders'));

      expect(find.textContaining('Announcements are for members'), findsOne);
      expect(find.text('Pitch night: send your decks'), findsNothing);

      await tester.tap(find.text('Ask to join'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw request'), findsOneWidget);
    });

    testWidgets('an admin approves a request', (tester) async {
      await pump(tester, Routes.club('cl_photo'));

      expect(find.text('Requests to join (1)'), findsOneWidget);
      await tester.tap(find.byTooltip('Approve ${nameOf('u_maria')}'));
      await tester.pumpAndSettle();

      expect(find.text('No one is waiting right now.'), findsOneWidget);
      expect(find.textContaining('3 members'), findsOneWidget);
    });

    testWidgets('an admin posts an announcement', (tester) async {
      await pump(tester, Routes.club('cl_photo'));

      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Exhibition');
      await tester.enterText(find.byType(TextField).last, 'Send photos.');
      await tester.tap(find.text('Post announcement'));
      await tester.pumpAndSettle();

      expect(find.text('Exhibition'), findsOneWidget);
      expect(find.text('New announcement'), findsNothing);
    });

    testWidgets('leaving asks first', (tester) async {
      await pump(tester, Routes.club('cl_coding'));

      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('Leave Coding Club?'), findsOneWidget);
      await tester.tap(find.text('Leave').last);
      await tester.pumpAndSettle();

      expect(find.text('Join club'), findsOneWidget);
    });

    testWidgets('a failed join is undone with a message', (tester) async {
      await pump(tester, Routes.club('cl_debate'));
      backend.offline = true;

      await tester.tap(find.text('Join club'));
      await tester.pumpAndSettle();

      expect(find.text('Join club'), findsOneWidget);
      expect(find.textContaining("You're offline"), findsOneWidget);
    });
  });

  group('event page', () {
    testWidgets('going and commenting', (tester) async {
      await pump(tester, Routes.event('e_hackathon'));

      expect(find.text('2 of 40 going · 38 left'), findsOneWidget);
      await tester.tap(find.text("I'm going"));
      await tester.pumpAndSettle();
      expect(find.text('3 of 40 going · 37 left'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Count me in');
      await tester.pump();
      await tester.tap(find.byTooltip('Post comment'));
      await tester.pumpAndSettle();
      expect(find.text('Count me in'), findsOneWidget);
      expect(find.text('Comments (3)'), findsOneWidget);
    });

    testWidgets('a full event says so', (tester) async {
      await pump(tester, Routes.event('e_jollof'));

      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Full'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('the host cancels after confirming', (tester) async {
      await pump(tester, Routes.event('e_buildlog'));

      await tester.tap(find.text('Cancel event'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel event').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('You cancelled this event'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
    });

    testWidgets('a cancelled event tells guests', (tester) async {
      await pump(tester, Routes.event('e_careers'));

      expect(find.text('The host cancelled this event.'), findsOneWidget);
      expect(find.text("I'm going"), findsNothing);
    });

    testWidgets('a failed comment comes back to the box', (tester) async {
      await pump(tester, Routes.event('e_hackathon'));
      backend.offline = true;

      await tester.enterText(find.byType(TextField), 'Count me in');
      await tester.pump();
      await tester.tap(find.byTooltip('Post comment'));
      await tester.pumpAndSettle();

      expect(find.text('Comments (2)'), findsOneWidget);
      expect(find.textContaining("You're offline"), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'Count me in');
    });
  });
}

String nameOf(String userId) {
  return switch (userId) {
    'u_maria' => 'Maria Hope',
    _ => userId,
  };
}

const _sections = '/sections';

/// Stands in for the retired Network screen: the three sections in tabs.
class _SectionsHost extends StatelessWidget {
  const _SectionsHost();

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 3,
      child: Scaffold(
        body: Column(
          children: [
            TabBar(
              tabs: [
                Tab(text: 'Ventures'),
                Tab(text: 'Clubs'),
                Tab(text: 'Events'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [VenturesSection(), ClubsSection(), EventsSection()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
