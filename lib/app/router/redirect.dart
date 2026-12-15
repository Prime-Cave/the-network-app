import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';

/// Decides where the user is allowed to be, given the auth state.
///
/// Returns the path to send them to, or null when [location] is fine. Kept as
/// a pure function so the rules can be unit tested without a router.
///
/// - Session not checked yet: splash.
/// - Signed out: sign-in.
/// - Signed in, onboarding unfinished: onboarding.
/// - Signed in and onboarded: anywhere except the entry screens. Splash and
///   sign-in bounce to Home, where the app opens (spec F1); onboarding, just
///   finished, goes to "Where are you going this week?" once.
String? resolveRedirect({required AuthState auth, required String location}) {
  switch (auth) {
    case AuthUnknown():
      return location == Routes.splash ? null : Routes.splash;
    case AuthSignedOut():
      return location == Routes.signIn ? null : Routes.signIn;
    case AuthSignedIn(:final user):
      if (!user.onboardingComplete) {
        return location == Routes.onboarding ? null : Routes.onboarding;
      }
      // Just finished onboarding: "Where are you going this week?" once.
      if (location == Routes.onboarding) return Routes.peopleWeekFirst;
      const entryScreens = {Routes.splash, Routes.signIn};
      return entryScreens.contains(location) ? Routes.home : null;
  }
}
