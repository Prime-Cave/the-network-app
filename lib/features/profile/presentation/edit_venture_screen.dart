import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/presentation/edit_venture_cubit.dart';

/// Add or edit your venture (spec F18): name, one-liner, stage, link and
/// what you're looking for.
class EditVentureScreen extends StatefulWidget {
  const EditVentureScreen({super.key});

  @override
  State<EditVentureScreen> createState() => _EditVentureScreenState();
}

class _EditVentureScreenState extends State<EditVentureScreen> {
  late final TextEditingController _name;
  late final TextEditingController _oneLiner;
  late final TextEditingController _url;
  late final TextEditingController _lookingFor;

  @override
  void initState() {
    super.initState();
    final venture = context.read<EditVentureCubit>().state.venture;
    _name = TextEditingController(text: venture.name);
    _oneLiner = TextEditingController(text: venture.oneLiner);
    _url = TextEditingController(text: venture.url ?? '');
    _lookingFor = TextEditingController(text: venture.lookingFor);
  }

  @override
  void dispose() {
    _name.dispose();
    _oneLiner.dispose();
    _url.dispose();
    _lookingFor.dispose();
    super.dispose();
  }

  Future<void> _remove(EditVentureCubit cubit) async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Remove your venture?',
      message: 'It comes off your profile. You can add it again any time.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (confirmed) {
      await cubit.remove();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EditVentureCubit>();
    return BlocConsumer<EditVentureCubit, EditVentureState>(
      listenWhen: (a, b) => a.status != b.status || a.failure != b.failure,
      listener: (context, state) {
        if (state.status == EditVentureStatus.saved) {
          Navigator.of(context).maybePop();
        } else if (state.failure case final failure?) {
          showAppToast(context, failure.message);
        }
      },
      builder: (context, state) {
        final saving = state.status == EditVentureStatus.saving;
        final problem = state.problem;
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                ScreenHeader(
                  title: state.isExisting ? 'Your venture' : 'Add your venture',
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpace.s4),
                    children: [
                      LabeledField(
                        label: 'Name',
                        child: TextField(
                          key: const Key('venture-name'),
                          controller: _name,
                          maxLength: ProfileVenture.nameMaxLength,
                          textCapitalization: TextCapitalization.words,
                          decoration: appInputDecoration(
                            context,
                            hintText: 'Kora',
                          ),
                          onChanged: (v) => cubit.edit(name: v),
                        ),
                      ),
                      LabeledField(
                        label: 'One line about it',
                        child: TextField(
                          key: const Key('venture-one-liner'),
                          controller: _oneLiner,
                          maxLength: ProfileVenture.oneLinerMaxLength,
                          decoration: appInputDecoration(
                            context,
                            hintText: 'Savings groups for students',
                          ),
                          onChanged: (v) => cubit.edit(oneLiner: v),
                        ),
                      ),
                      LabeledField(
                        label: 'Stage',
                        child: Wrap(
                          spacing: AppSpace.s2,
                          runSpacing: AppSpace.s2,
                          children: [
                            for (final stage in VentureStage.values)
                              AppChoiceChip(
                                label: stage.label,
                                selected: state.venture.stage == stage,
                                onTap: () => cubit.edit(stage: stage),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpace.s4),
                      LabeledField(
                        label: 'Looking for',
                        child: TextField(
                          controller: _lookingFor,
                          maxLength: ProfileVenture.lookingForMaxLength,
                          decoration: appInputDecoration(
                            context,
                            hintText: 'a designer, 5 hrs a week',
                          ),
                          onChanged: (v) => cubit.edit(lookingFor: v),
                        ),
                      ),
                      LabeledField(
                        label: 'Link (optional)',
                        child: TextField(
                          controller: _url,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: appInputDecoration(
                            context,
                            hintText: 'https://',
                          ),
                          onChanged: (v) => cubit.edit(url: v),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s5),
                      AppButton.primary(
                        key: const Key('venture-save'),
                        label: saving ? 'Saving…' : problem ?? 'Save venture',
                        expand: true,
                        onPressed: saving || problem != null
                            ? null
                            : cubit.save,
                      ),
                      if (state.isExisting) ...[
                        const SizedBox(height: AppSpace.s3),
                        AppButton.ghost(
                          label: 'Remove venture',
                          onPressed: saving ? null : () => _remove(cubit),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
