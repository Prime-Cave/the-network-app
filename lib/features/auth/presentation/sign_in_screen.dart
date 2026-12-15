import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_logo.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/auth/presentation/sign_in_cubit.dart';
import 'package:the_network_app/features/profile/domain/university.dart';

/// Sign-in with a school Google account, the only way into the app.
///
/// Expects a [SignInCubit] to be provided above it.
class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  void _onStateChanged(BuildContext context, SignInState state) {
    final user = state.user;
    final failure = state.failure;
    if (state.status == SignInStatus.success && user != null) {
      // The router reacts to the auth state and leaves this screen.
      context.read<AuthCubit>().setSignedIn(user);
    } else if (state.status == SignInStatus.failure && failure != null) {
      showAppToast(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = context.textStyles;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpace.s8),
              Row(
                children: [
                  const AppLogo(size: 32),
                  const SizedBox(width: AppSpace.s2),
                  Text('Familiar', style: text.headlineSmall),
                ],
              ),
              const SizedBox(height: AppSpace.s3),
              Text(
                "You've seen them around. Now say\u00A0hi.",
                style: text.displaySmall,
              ),
              const SizedBox(height: AppSpace.s3),
              Text(
                'Meet the students you keep crossing paths with, by name.',
                style: text.bodyLarge?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 40),
              BlocConsumer<SignInCubit, SignInState>(
                listenWhen: (previous, current) =>
                    previous.status != current.status,
                listener: _onStateChanged,
                builder: (context, state) => _SignInCard(isBusy: state.isBusy),
              ),
              const SizedBox(height: AppSpace.s8),
              Center(
                child: Text(
                  '© ${DateTime.now().year} Familiar',
                  style: text.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s6),
            ],
          ),
        ),
      ),
    );
  }
}

/// The contrasting card that holds the Google button.
///
/// It is drawn in the theme's primary colour, so it is navy with a white
/// button in light mode and the reverse in dark mode.
class _SignInCard extends StatelessWidget {
  const _SignInCard({required this.isBusy});

  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final domains = Universities.all
        .expand((university) => university.emailDomains)
        .map((domain) => '@$domain')
        .join(', ');

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: ColoredBox(
        color: colors.primary,
        child: Stack(
          children: [
            // Decorative watermark.
            Positioned(
              // About a fifth of the 200px logo hangs off the edge.
              right: -42,
              top: -AppSpace.s8,
              child: Opacity(
                opacity: 0.12,
                child: AppLogo(size: 200, color: colors.onPrimary),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.s6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Sign in to continue',
                    style: text.headlineSmall?.copyWith(
                      color: colors.onPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    'Use your school Google account ($domains).',
                    style: text.bodyMedium?.copyWith(color: colors.onPrimary),
                  ),
                  const SizedBox(height: AppSpace.s5),
                  AppButton.primary(
                    label: 'Sign in with Google',
                    onAccent: true,
                    expand: true,
                    loading: isBusy,
                    leading: SvgPicture.asset(
                      'assets/google_logo.svg',
                      width: 18,
                      height: 18,
                      excludeFromSemantics: true,
                    ),
                    onPressed: context.read<SignInCubit>().signInWithGoogle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
