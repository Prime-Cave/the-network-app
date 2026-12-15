import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/presentation/add_club_cubit.dart';

/// Starts a club with the signed-in student as its admin.
///
/// Expects an [AddClubCubit] to be provided above it.
class AddClubScreen extends StatefulWidget {
  const AddClubScreen({super.key});

  @override
  State<AddClubScreen> createState() => _AddClubScreenState();
}

class _AddClubScreenState extends State<AddClubScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _description = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _onStateChanged(BuildContext context, AddClubState state) {
    final failure = state.failure;
    final created = state.created;
    if (state.status == AddClubStatus.saved && created != null) {
      showAppToast(context, 'Club started');
      context.pushReplacement(Routes.club(created.id));
    } else if (state.status == AddClubStatus.failure && failure != null) {
      showAppToast(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AddClubCubit>();

    return BlocListener<AddClubCubit, AddClubState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _onStateChanged,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Start a club'),
              Expanded(
                child: BlocBuilder<AddClubCubit, AddClubState>(
                  buildWhen: (previous, current) =>
                      previous.errors != current.errors ||
                      previous.draft.category != current.draft.category ||
                      previous.draft.privacy != current.draft.privacy,
                  builder: (context, state) {
                    final draft = state.draft;
                    final errors = state.errors;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.s4,
                        AppSpace.s3,
                        AppSpace.s4,
                        AppSpace.s5,
                      ),
                      children: [
                        Text(
                          "You'll be the club's admin: you approve who joins "
                          'a private club and post announcements. The club '
                          'gets its own group chat.',
                          style: context.textStyles.bodyMedium?.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s5),
                        LabeledField(
                          label: 'Name',
                          child: TextField(
                            controller: _name,
                            maxLength: AppConfig.clubNameMaxLength,
                            textCapitalization: TextCapitalization.words,
                            onChanged: (value) => cubit.draftChanged(
                              cubit.state.draft.copyWith(name: value),
                            ),
                            decoration: appInputDecoration(
                              context,
                              hintText: 'Coding Club',
                              errorText: errors[ClubField.name],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s3),
                        LabeledField(
                          label: 'Category',
                          child: SelectField(
                            title: 'Category',
                            hint: 'Choose a category',
                            options: ClubCategories.all,
                            value: draft.category,
                            errorText: errors[ClubField.category],
                            onChanged: (value) => cubit.draftChanged(
                              cubit.state.draft.copyWith(category: value),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s4),
                        LabeledField(
                          label: 'What is it about?',
                          child: TextField(
                            controller: _description,
                            minLines: 3,
                            maxLines: 6,
                            maxLength: AppConfig.clubDescriptionMaxLength,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (value) => cubit.draftChanged(
                              cubit.state.draft.copyWith(description: value),
                            ),
                            decoration: appInputDecoration(
                              context,
                              hintText: 'When you meet and what you do',
                              errorText: errors[ClubField.description],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s3),
                        LabeledField(
                          label: 'Who can join',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  for (final privacy in ClubPrivacy.values) ...[
                                    SelectableChip(
                                      label: privacy.label,
                                      selected: draft.privacy == privacy,
                                      onTap: () => cubit.draftChanged(
                                        cubit.state.draft.copyWith(
                                          privacy: privacy,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpace.s2),
                                  ],
                                ],
                              ),
                              const SizedBox(height: AppSpace.s2),
                              Text(
                                draft.privacy == ClubPrivacy.public
                                    ? 'Anyone can join straight away and '
                                          'read announcements.'
                                    : 'Students ask to join and you approve '
                                          'them. Announcements are for '
                                          'members only.',
                                style: context.textStyles.bodySmall?.copyWith(
                                  color: context.colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.s4,
                  AppSpace.s2,
                  AppSpace.s4,
                  AppSpace.s5,
                ),
                child: BlocSelector<AddClubCubit, AddClubState, bool>(
                  selector: (state) => state.isSaving,
                  builder: (context, isSaving) {
                    return PrimaryButton(
                      label: 'Start club',
                      isLoading: isSaving,
                      onPressed: cubit.submit,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
