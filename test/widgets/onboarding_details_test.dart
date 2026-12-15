import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_screen.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/university.dart';

import '../helpers.dart';

/// Onboarding step 1 takes the name from the Google account (spec F1).
void main() {
  late MockBackend backend;
  late AuthCubit auth;

  /// Opens onboarding for a new account named [firstName] [lastName], as
  /// Google would give it.
  Future<void> pumpOnboarding(
    WidgetTester tester, {
    required String firstName,
    String lastName = '',
  }) async {
    backend = createBackend(signedIn: false);
    final created = backend.createUser(
      email: 'fresh.student@alustudent.com',
      university: Universities.alu,
      firstName: firstName,
      lastName: lastName,
    );
    backend.currentUserId = created.id;
    final user = backend.profileFor(created.id);
    final profiles = MockProfileRepository(backend);
    auth = AuthCubit(
      authRepository: MockAuthRepository(backend),
      profileRepository: profiles,
    )..setSignedIn(user);
    addTearDown(auth.close);
    final onboarding = OnboardingCubit(
      profileRepository: profiles,
      universityId: user.universityId,
      firstName: user.firstName,
      lastName: user.lastName,
    );
    addTearDown(onboarding.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: auth),
          BlocProvider.value(value: onboarding),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the Google name instead of asking for it', (tester) async {
    await pumpOnboarding(tester, firstName: 'Fresh', lastName: 'Student');

    expect(find.text('Fresh Student'), findsOneWidget);
    expect(find.text('First name'), findsNothing);
    expect(find.text('Last name'), findsNothing);
  });

  testWidgets('asks for a name only when the account has none', (tester) async {
    await pumpOnboarding(tester, firstName: '');

    // The field's label and its hint.
    expect(find.text('First name'), findsWidgets);
  });

  testWidgets('back on the first step returns to sign-in', (tester) async {
    await pumpOnboarding(tester, firstName: 'Fresh', lastName: 'Student');

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(auth.state, isA<AuthSignedOut>());
  });
}
