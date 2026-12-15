import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/app/router/redirect.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

void main() {
  final newUser = UserProfile(
    id: 'u_1',
    email: 'student@alustudent.com',
    universityId: 'alu',
    joinedAt: DateTime(2026),
  );
  final onboardedUser = newUser.copyWith(onboardingComplete: true);

  group('resolveRedirect', () {
    test('holds everyone on splash until the session is known', () {
      const auth = AuthUnknown();

      expect(resolveRedirect(auth: auth, location: Routes.home), Routes.splash);
      expect(resolveRedirect(auth: auth, location: Routes.splash), isNull);
    });

    test('sends signed-out users to sign-in', () {
      const auth = AuthSignedOut();

      expect(resolveRedirect(auth: auth, location: Routes.me), Routes.signIn);
      expect(
        resolveRedirect(auth: auth, location: Routes.splash),
        Routes.signIn,
      );
      expect(resolveRedirect(auth: auth, location: Routes.signIn), isNull);
    });

    test('keeps users in onboarding until they finish it', () {
      final auth = AuthSignedIn(newUser);

      expect(
        resolveRedirect(auth: auth, location: Routes.home),
        Routes.onboarding,
      );
      expect(
        resolveRedirect(auth: auth, location: Routes.signIn),
        Routes.onboarding,
      );
      expect(resolveRedirect(auth: auth, location: Routes.onboarding), isNull);
    });

    test('moves onboarded users off the entry screens to Home', () {
      final auth = AuthSignedIn(onboardedUser);

      for (final entry in [Routes.splash, Routes.signIn]) {
        expect(resolveRedirect(auth: auth, location: entry), Routes.home);
      }
    });

    test('sends a student who just finished onboarding to the week step', () {
      final auth = AuthSignedIn(onboardedUser);

      expect(
        resolveRedirect(auth: auth, location: Routes.onboarding),
        Routes.peopleWeekFirst,
      );
    });

    test('lets onboarded users go anywhere else', () {
      final auth = AuthSignedIn(onboardedUser);

      for (final location in [
        Routes.home,
        Routes.peopleFind,
        Routes.chat,
        Routes.conversation('c_1'),
        Routes.settings,
        Routes.user('u_2'),
      ]) {
        expect(resolveRedirect(auth: auth, location: location), isNull);
      }
    });
  });
}
