import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/onboarding/domain/onboarding_catalog.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_state.dart';
import 'package:the_network_app/features/onboarding/presentation/widgets/onboarding_header.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Step 2: pick at least 3 interests, with a live tray of students who
/// share them (spec F2).
class InterestsStep extends StatelessWidget {
  const InterestsStep({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OnboardingCubit>();

    return BlocBuilder<OnboardingCubit, OnboardingState>(
      builder: (context, state) {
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
                    OnboardingHeader(
                      title: 'Your interests',
                      step: 2,
                      totalSteps: state.totalSteps,
                      onBack: cubit.back,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: AppSpace.s3),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Pick 3 or more. We'll introduce you to students "
                            'who share them.',
                            style: context.textStyles.bodyMedium?.copyWith(
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s6),
                          _ChipSection(
                            title: '# Interests',
                            options: OnboardingCatalog.interests,
                            selected: state.interests,
                            onToggle: cubit.toggleInterest,
                          ),
                          const SizedBox(height: AppSpace.s6),
                          _Tray(
                            people: state.tray,
                            hasPicked: state.interests.isNotEmpty,
                          ),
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
              child: PrimaryButton(
                label: switch (state.interestsMissing) {
                  0 => 'Meet them',
                  3 => 'Pick 3 to continue',
                  final n => 'Pick $n more',
                },
                icon: Icons.chevron_right_rounded,
                onPressed: state.hasSelection
                    ? cubit.continueFromInterests
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Up to 4 students who share a picked interest, so the student sees
/// there are people here like them (spec F2).
class _Tray extends StatelessWidget {
  const _Tray({required this.people, required this.hasPicked});

  final List<UserSummary> people;
  final bool hasPicked;

  String get _caption {
    if (people.isEmpty) {
      return 'Nobody yet. You could be the first.';
    }
    final names = [for (final p in people) p.displayName.split(' ').first];
    final who = names.length == 1
        ? names.single
        : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
    return '$who ${people.length == 1 ? 'is' : 'are'} into this too';
  }

  @override
  Widget build(BuildContext context) {
    if (!hasPicked) {
      return const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          for (final (i, person) in people.indexed)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s1),
              child: TiltedAvatar(
                userId: person.id,
                name: person.displayName,
                photoUrl: person.photoUrl,
                size: 36,
                tiltIndex: i,
              ),
            ),
          if (people.isNotEmpty) const SizedBox(width: AppSpace.s2),
          Expanded(
            child: Text(
              _caption,
              key: const Key('interest-tray'),
              style: context.textStyles.bodyMedium?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipSection extends StatelessWidget {
  const _ChipSection({
    required this.title,
    required this.options,
    required this.selected,
    required this.onToggle,
  });

  final String title;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.textStyles.titleMedium),
        const SizedBox(height: AppSpace.s3),
        Wrap(
          spacing: AppSpace.s3,
          runSpacing: AppSpace.s3,
          children: [
            for (final option in options)
              SelectableChip(
                label: option,
                selected: selected.contains(option),
                onTap: () => onToggle(option),
              ),
          ],
        ),
      ],
    );
  }
}
