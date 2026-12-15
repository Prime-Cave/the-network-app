import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/app/shell/app_shell.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/core/widgets/cg/floating_nav_bar.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';

/// The shell maps the floating nav's five items onto four branches and the
/// Create modal (spec 4.2). Replaces the old bottom-nav test along with the
/// bottom nav itself.
void main() {
  Widget named(String name) => Scaffold(body: Text(name));

  Future<GoRouter> pumpShell(WidgetTester tester) async {
    final deps = AppDependencies.mock();
    final auth = AuthCubit(
      authRepository: deps.authRepository,
      profileRepository: deps.profileRepository,
    );
    addTearDown(auth.close);
    final router = GoRouter(
      initialLocation: Routes.home,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(navigationShell: shell),
          branches: [
            for (final path in [
              Routes.home,
              Routes.people,
              Routes.chat,
              Routes.me,
            ])
              StatefulShellBranch(
                routes: [GoRoute(path: path, builder: (_, _) => named(path))],
              ),
          ],
        ),
        GoRoute(path: Routes.create, builder: (_, _) => named('create')),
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
    return router;
  }

  testWidgets('each nav item opens its tab', (tester) async {
    final router = await pumpShell(tester);

    final expected = {
      'People': Routes.people,
      'Chat': Routes.chat,
      'You': Routes.me,
      'Home': Routes.home,
    };
    for (final MapEntry(key: label, value: path) in expected.entries) {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        path,
        reason: label,
      );
      expect(find.text(path), findsOneWidget);
    }
  });

  testWidgets('Create opens the composer above the tabs', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.bySemanticsLabel('Create a post'));
    await tester.pumpAndSettle();

    // Pushed, so the tabs stay underneath and Close returns to them.
    expect(find.text('create'), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
  });

  testWidgets('gives each tab its own icon', (tester) async {
    // Regression from the old bottom nav: Search was drawn with the chat icon.
    await pumpShell(tester);

    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.byIcon(Icons.people_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);
  });
}
