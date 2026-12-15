import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/features/onboarding/domain/onboarding_catalog.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';

/// Change your interests (at least 3, spec F2).
class EditInterestsScreen extends StatefulWidget {
  const EditInterestsScreen({super.key, required this.initial});

  final List<String> initial;

  @override
  State<EditInterestsScreen> createState() => _EditInterestsScreenState();
}

class _EditInterestsScreenState extends State<EditInterestsScreen> {
  late final Set<String> _picked = {...widget.initial};
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<ProfileRepository>().setInterests([
        for (final label in OnboardingCatalog.interests)
          if (_picked.contains(label)) label,
      ]);
      if (mounted) {
        await Navigator.of(context).maybePop();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, asFailure(error).message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final missing = OnboardingCatalog.minInterests - _picked.length;
    final label = _saving
        ? 'Saving…'
        : missing > 0
        ? 'Pick $missing more'
        : 'Save';
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Your interests'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpace.s4),
                child: Wrap(
                  spacing: AppSpace.s2,
                  runSpacing: AppSpace.s2,
                  children: [
                    for (final interest in OnboardingCatalog.interests)
                      AppChoiceChip(
                        label: interest,
                        selected: _picked.contains(interest),
                        onTap: () => setState(() {
                          if (!_picked.remove(interest)) {
                            _picked.add(interest);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.s4),
              child: AppButton.primary(
                label: label,
                expand: true,
                onPressed: _saving || missing > 0 ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
