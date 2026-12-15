import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/tokens/app_motion.g.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_state.dart';
import 'package:the_network_app/features/onboarding/presentation/steps/details_step.dart';
import 'package:the_network_app/features/onboarding/presentation/steps/interests_step.dart';
import 'package:the_network_app/features/onboarding/presentation/steps/venture_steps.dart';

/// Hosts the onboarding steps on a single route.
///
/// The current step lives in [OnboardingCubit], so the system back button and
/// the on-screen back button both ask the cubit to go back a step. From the
/// first step, both sign out and return to sign-in.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OnboardingCubit, OnboardingState>(
      listenWhen: (previous, current) =>
          previous.submitStatus != current.submitStatus,
      listener: (context, state) {
        final failure = state.submitFailure;
        if (state.submitStatus == SubmitStatus.failure && failure != null) {
          showAppToast(context, failure.message);
        }
      },
      buildWhen: (previous, current) => previous.step != current.step,
      builder: (context, state) {
        final Widget step;
        switch (state.step) {
          case OnboardingStep.details:
            step = const DetailsStep(key: ValueKey('details-step'));
          case OnboardingStep.interests:
            step = const InterestsStep(key: ValueKey('interests-step'));
          case OnboardingStep.ventureQuestion:
            step = const VentureQuestionStep(
              key: ValueKey('venture-question-step'),
            );
          case OnboardingStep.ventureDetails:
            step = const VentureDetailsStep(
              key: ValueKey('venture-details-step'),
            );
        }

        return PopScope(
          // Back always means "previous step"; from the first step it
          // returns to sign-in, so a student can switch Google accounts.
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) {
              return;
            }
            if (state.step == OnboardingStep.details) {
              context.read<AuthCubit>().signOut();
            } else {
              context.read<OnboardingCubit>().back();
            }
          },
          child: Scaffold(
            body: SafeArea(
              child: AnimatedSwitcher(
                duration: AppDurations.tap,
                layoutBuilder: (currentChild, previousChildren) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  );
                },
                child: step,
              ),
            ),
          ),
        );
      },
    );
  }
}
