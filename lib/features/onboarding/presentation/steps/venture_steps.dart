import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_state.dart';
import 'package:the_network_app/features/onboarding/presentation/widgets/onboarding_header.dart';
import 'package:the_network_app/features/ventures/presentation/widgets/venture_form_fields.dart';

/// Step 3: "Do you run a venture, NGO or business?"
///
/// "Yes" leads to the venture form; "No" finishes onboarding from here.
class VentureQuestionStep extends StatelessWidget {
  const VentureQuestionStep({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OnboardingCubit>();

    return BlocBuilder<OnboardingCubit, OnboardingState>(
      builder: (context, state) {
        final answer = state.hasVenture;
        return _StepLayout(
          header: OnboardingHeader(
            title: 'Your venture',
            step: 3,
            totalSteps: state.totalSteps,
            onBack: cubit.back,
          ),
          intro:
              'Do you run a venture, NGO, business or anything like it? '
              "We'll list it in the Ventures section so other students can "
              'find it.',
          body: Column(
            children: [
              _AnswerCard(
                title: 'Yes, I have one',
                subtitle: "You'll add its details next.",
                icon: Icons.rocket_launch_outlined,
                selected: answer == true,
                onTap: () => cubit.answerHasVenture(true),
              ),
              const SizedBox(height: AppSpace.s3),
              _AnswerCard(
                title: 'Not right now',
                subtitle: 'You can add one later from your profile.',
                icon: Icons.schedule_rounded,
                selected: answer == false,
                onTap: () => cubit.answerHasVenture(false),
              ),
            ],
          ),
          button: PrimaryButton(
            label: answer == true ? 'Add my venture' : 'Go to Home',
            icon: answer == true ? Icons.chevron_right_rounded : null,
            isLoading: state.isSubmitting,
            onPressed: answer == null
                ? null
                : cubit.continueFromVentureQuestion,
          ),
        );
      },
    );
  }
}

/// Step 4: the venture's details, then finish onboarding.
class VentureDetailsStep extends StatelessWidget {
  const VentureDetailsStep({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OnboardingCubit>();

    return BlocBuilder<OnboardingCubit, OnboardingState>(
      buildWhen: (previous, current) =>
          previous.ventureErrors != current.ventureErrors ||
          previous.isSubmitting != current.isSubmitting ||
          previous.totalSteps != current.totalSteps,
      builder: (context, state) {
        return _StepLayout(
          header: OnboardingHeader(
            title: 'Venture details',
            step: 4,
            totalSteps: state.totalSteps,
            onBack: cubit.back,
          ),
          intro:
              'Tell students what it is and how to reach it. Only the name, '
              'kind, category and description are required.',
          body: VentureFormFields(
            initial: state.venture,
            errors: state.ventureErrors,
            onChanged: cubit.ventureChanged,
          ),
          button: PrimaryButton(
            label: 'Save venture',
            isLoading: state.isSubmitting,
            onPressed: cubit.submit,
          ),
        );
      },
    );
  }
}

/// Header, intro line and scrolling body, with the main button pinned below.
class _StepLayout extends StatelessWidget {
  const _StepLayout({
    required this.header,
    required this.intro,
    required this.body,
    required this.button,
  });

  final Widget header;
  final String intro;
  final Widget body;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.s2,
              AppSpace.s2,
              AppSpace.s4,
              AppSpace.s5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                Padding(
                  padding: const EdgeInsets.only(left: AppSpace.s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        intro,
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpace.s6),
                      body,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s4,
            0,
            AppSpace.s4,
            AppSpace.s5,
          ),
          child: button,
        ),
      ],
    );
  }
}

/// A large, selectable answer to the venture question.
class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
        width: selected ? 2 : 1,
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        // A light fill keeps the title and icon readable in both themes; the
        // thicker primary border and filled radio mark the choice.
        color: selected ? colors.surfaceContainerHigh : colors.surface,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s4),
            child: Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: AppSpace.s4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      const SizedBox(height: AppSpace.s1),
                      Text(
                        subtitle,
                        style: text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected ? colors.primary : colors.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
