import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';

/// The "Step 2 of 3" badge.
class StepBadge extends StatelessWidget {
  const StepBadge({super.key, required this.step, this.total = 2});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s3,
        vertical: AppSpace.s2,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Text(
        'Step $step of $total',
        style: context.textStyles.labelLarge?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Title row for an onboarding step: optional back button, title, badge.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({
    super.key,
    required this.title,
    required this.step,
    required this.totalSteps,
    this.onBack,
  });

  final String title;
  final int step;
  final int totalSteps;

  /// Null on the first step, which has nothing to go back to.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (onBack != null)
          IconButton(
            onPressed: onBack,
            tooltip: 'Back',
            icon: const Icon(Icons.chevron_left_rounded),
          )
        else
          // Lines the title up with the content below it.
          const SizedBox(width: AppSpace.s3, height: 48),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: context.textStyles.titleLarge,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s2),
        StepBadge(step: step, total: totalSteps),
      ],
    );
  }
}
