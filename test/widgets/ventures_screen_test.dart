import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/ventures/data/mock_venture_repository.dart';
import 'package:the_network_app/features/ventures/presentation/venture_detail_cubit.dart';
import 'package:the_network_app/features/ventures/presentation/venture_detail_screen.dart';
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
    final ventures = MockVentureRepository(backend);

    Widget named(String name) => Scaffold(body: Text('route: $name'));

    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/ventures-section',
          builder: (context, state) => BlocProvider(
            create: (context) =>
                VenturesCubit(ventures, debounce: Duration.zero)..load(),
            child: const Scaffold(body: VenturesSection()),
          ),
        ),
        GoRoute(
          path: Routes.addVenture,
          builder: (context, state) => named('add venture'),
        ),
        GoRoute(
          path: Routes.venturePattern,
          builder: (context, state) => BlocProvider(
            create: (context) => VentureDetailCubit(
              repository: ventures,
              ventureId: state.pathParameters['ventureId']!,
            )..load(),
            child: const VentureDetailScreen(),
          ),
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

  group('directory', () {
    testWidgets('lists every venture with its kind and founder', (
      tester,
    ) async {
      await pump(tester, '/ventures-section');

      expect(find.text('Search ventures, sectors or founders'), findsOneWidget);
      expect(find.text('CampusRide'), findsOneWidget);
      expect(find.text('Girls Who Lead Africa'), findsOneWidget);
      expect(find.text('NGO · Education'), findsOneWidget);
      expect(find.textContaining('by @'), findsNWidgets(4));
    });

    testWidgets('filters by kind', (tester) async {
      await pump(tester, '/ventures-section');

      await tester.tap(find.text('Business'));
      await tester.pumpAndSettle();

      expect(find.text('Shola Studio'), findsOneWidget);
      expect(find.text('CampusRide'), findsNothing);
    });

    testWidgets('searches, and says when nothing matches', (tester) async {
      await pump(tester, '/ventures-section');

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();

      expect(find.text('Nothing matches'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('CampusRide'), findsOneWidget);
    });

    testWidgets('opens a venture and the add form', (tester) async {
      await pump(tester, '/ventures-section');

      await tester.tap(find.text('Shola Studio'));
      await tester.pumpAndSettle();
      expect(find.text('Business · Creative & Media'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add your venture'));
      await tester.pumpAndSettle();
      expect(find.text('route: add venture'), findsOneWidget);
    });

    testWidgets('offers "Try again" when offline', (tester) async {
      backend.offline = true;
      await pump(tester, '/ventures-section');

      expect(find.text('Try again'), findsOneWidget);

      backend.offline = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('CampusRide'), findsOneWidget);
    });
  });

  group('venture page', () {
    testWidgets('shows the mission, contacts and founder', (tester) async {
      await pump(tester, Routes.venture('v_girls_lead'));

      expect(find.text('Girls Who Lead Africa'), findsOneWidget);
      expect(find.text('Every girl leaves school ready to lead.'), findsOne);
      expect(find.text('hello@example.com'), findsOneWidget);
      expect(find.textContaining('Since 2024'), findsOneWidget);
    });

    testWidgets('copies a contact when tapped', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pump(tester, Routes.venture('v_girls_lead'));

      await tester.tap(find.text('hello@example.com'));
      await tester.pumpAndSettle();

      expect(copied, ['hello@example.com']);
      expect(find.text('Email copied'), findsOneWidget);
    });

    testWidgets("opens the founder's profile", (tester) async {
      await pump(tester, Routes.venture('v_girls_lead'));

      await tester.tap(find.bySemanticsLabel(RegExp("^Open .*'s profile")));
      await tester.pumpAndSettle();

      expect(find.text('route: user u_maria'), findsOneWidget);
    });

    testWidgets('your own venture opens your Profile tab', (tester) async {
      await pump(tester, Routes.venture('v_buildlog'));

      await tester.tap(find.bySemanticsLabel(RegExp("^Open .*'s profile")));
      await tester.pumpAndSettle();

      expect(find.text('route: my profile'), findsOneWidget);
    });

    testWidgets('offers "Try again" for a page that failed', (tester) async {
      backend.offline = true;
      await pump(tester, Routes.venture('v_buildlog'));

      expect(find.text('Try again'), findsOneWidget);
    });
  });
}
