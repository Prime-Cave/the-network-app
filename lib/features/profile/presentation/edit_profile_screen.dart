import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/presentation/edit_profile_cubit.dart';
import 'package:the_network_app/features/profile/presentation/widgets/origin_fields.dart';

/// Edit the signed-in user's username, name, university, programme, bio and
/// links.
///
/// Expects an [EditProfileCubit] to be provided above it.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  /// The profile as it was when the screen opened.
  final UserProfile profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _username;
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _bio;
  final TextEditingController _link = TextEditingController();
  bool _showProgrammeError = false;
  bool _showIntakeError = false;

  @override
  void initState() {
    super.initState();
    _username = TextEditingController(text: widget.profile.username);
    _firstName = TextEditingController(text: widget.profile.firstName);
    _lastName = TextEditingController(text: widget.profile.lastName);
    _bio = TextEditingController(text: widget.profile.bio);
  }

  @override
  void dispose() {
    _username.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _bio.dispose();
    _link.dispose();
    super.dispose();
  }

  void _addLink() {
    if (context.read<EditProfileCubit>().addLink(_link.text)) {
      _link.clear();
    }
  }

  Future<void> _save() async {
    final cubit = context.read<EditProfileCubit>();
    final isFormValid = _formKey.currentState?.validate() ?? false;
    final hasProgramme = cubit.state.programme != null;
    // An intake can only go missing by switching university; a profile that
    // never had one may still be saved without it.
    final lostIntake =
        widget.profile.intake != null && cubit.state.intake == null;
    setState(() {
      _showProgrammeError = !hasProgramme;
      _showIntakeError = lostIntake;
    });
    if (!isFormValid || !hasProgramme || lostIntake) {
      return;
    }
    FocusScope.of(context).unfocus();

    final linksBefore = cubit.state.links.length;
    await cubit.save(
      firstName: _firstName.text,
      lastName: _lastName.text,
      bio: _bio.text,
      pendingLink: _link.text,
    );
    // The cubit added whatever was left in the link field, so clear it.
    if (mounted && cubit.state.links.length > linksBefore) {
      _link.clear();
    }
  }

  void _onStateChanged(BuildContext context, EditProfileState state) {
    final failure = state.failure;
    if (state.status == EditProfileStatus.saved) {
      showAppToast(context, 'Profile updated');
      Navigator.of(context).maybePop();
    } else if (state.status == EditProfileStatus.failure && failure != null) {
      showAppToast(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EditProfileCubit>();

    return BlocConsumer<EditProfileCubit, EditProfileState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _onStateChanged,
      builder: (context, state) {
        final university = Universities.byId(state.universityId);

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                const ScreenHeader(title: 'Edit profile'),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.s4,
                    ),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: AppSpace.s4),
                          Center(
                            child: TiltedAvatar(
                              userId: widget.profile.id,
                              name: widget.profile.displayName,
                              photoUrl: widget.profile.photoUrl,
                              color: personColor(
                                chosen: widget.profile.profileColor,
                                seed: widget.profile.id,
                              ),
                              size: 100,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s5),
                          LabeledField(
                            label: 'Username',
                            child: _UsernameField(
                              controller: _username,
                              state: state,
                              onChanged: cubit.usernameChanged,
                              onRetry: cubit.retryUsernameCheck,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: LabeledField(
                                  label: 'First name',
                                  child: TextFormField(
                                    controller: _firstName,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    validator: (value) =>
                                        Validators.requiredName(
                                          value,
                                          fieldName: 'first name',
                                        ),
                                    decoration: appInputDecoration(context),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpace.s3),
                              Expanded(
                                child: LabeledField(
                                  label: 'Last name',
                                  child: TextFormField(
                                    controller: _lastName,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    validator: (value) =>
                                        Validators.requiredName(
                                          value,
                                          fieldName: 'last name',
                                        ),
                                    decoration: appInputDecoration(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.s4),
                          LabeledField(
                            label: 'Program of study',
                            child: SelectField(
                              title: 'Program of study',
                              hint: 'Select your program of study',
                              options: university?.programmes ?? const [],
                              value: state.programme,
                              onChanged: (programme) {
                                setState(() => _showProgrammeError = false);
                                cubit.programmeChanged(programme);
                              },
                              errorText:
                                  _showProgrammeError && state.programme == null
                                  ? 'Choose your program of study.'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s4),
                          LabeledField(
                            label: 'Intake',
                            child: IntakeSelectField(
                              options: cubit.intakeOptions,
                              value: state.intake,
                              onChanged: (intake) {
                                setState(() => _showIntakeError = false);
                                cubit.intakeChanged(intake);
                              },
                              errorText:
                                  _showIntakeError && state.intake == null
                                  ? 'Choose your intake.'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s4),
                          LabeledField(
                            label: 'Country',
                            child: CountrySelectField(
                              value: state.countryCode,
                              onChanged: cubit.countryChanged,
                            ),
                          ),
                          if (state.countryCode != widget.profile.countryCode)
                            Padding(
                              padding: const EdgeInsets.only(top: AppSpace.s1),
                              child: Text(
                                "You'll move to the group chat for your new "
                                'country.',
                                style: context.textStyles.bodySmall?.copyWith(
                                  color: context.colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          const SizedBox(height: AppSpace.s4),
                          LabeledField(
                            label: 'Bio',
                            child: TextFormField(
                              controller: _bio,
                              minLines: 3,
                              maxLines: 5,
                              maxLength: AppConfig.bioMaxLength,
                              textCapitalization: TextCapitalization.sentences,
                              validator: Validators.bio,
                              decoration: appInputDecoration(
                                context,
                                hintText: 'Write anything here',
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpace.s4),
                          LabeledField(
                            label: 'Links',
                            child: _LinksEditor(
                              state: state,
                              controller: _link,
                              onAdd: _addLink,
                              onRemoveAt: cubit.removeLinkAt,
                              onEdited: cubit.clearLinkError,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s6),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.s4,
                    AppSpace.s2,
                    AppSpace.s4,
                    AppSpace.s5,
                  ),
                  child: PrimaryButton(
                    label: 'Save',
                    icon: Icons.chevron_right_rounded,
                    isLoading: state.isSaving,
                    // Disabled while the username is invalid, taken or
                    // still being checked.
                    onPressed: state.isUsernameReady ? _save : null,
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

/// The username input with its availability feedback underneath.
class _UsernameField extends StatelessWidget {
  const _UsernameField({
    required this.controller,
    required this.state,
    required this.onChanged,
    required this.onRetry,
  });

  final TextEditingController controller;
  final EditProfileState state;
  final ValueChanged<String> onChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final message = state.usernameMessage ?? '';
    final muted = text.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final danger = text.bodySmall?.copyWith(color: colors.error);

    final Color? borderColor;
    final Widget feedback;
    switch (state.usernameStatus) {
      case UsernameStatus.unchanged:
        borderColor = null;
        feedback = Text(
          '${AppConfig.usernameMinLength} to ${AppConfig.usernameMaxLength} '
          'characters: lowercase letters, numbers, dots and underscores.',
          style: muted,
        );
      case UsernameStatus.checking:
        borderColor = null;
        feedback = Row(
          children: [
            const SizedBox.square(
              dimension: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpace.s2),
            Text('Checking availability...', style: muted),
          ],
        );
      case UsernameStatus.available:
        borderColor = context.tokens.accent;
        feedback = Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              size: 16,
              color: context.tokens.accent,
            ),
            const SizedBox(width: AppSpace.s1),
            Expanded(child: Text(message, style: muted)),
          ],
        );
      case UsernameStatus.invalid:
      case UsernameStatus.taken:
        borderColor = colors.error;
        feedback = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_rounded, size: 16, color: colors.error),
            const SizedBox(width: AppSpace.s1),
            Expanded(child: Text(message, style: danger)),
          ],
        );
      case UsernameStatus.error:
        borderColor = colors.error;
        feedback = Row(
          children: [
            Expanded(child: Text(message, style: danger)),
            AppButton.ghost(label: 'Try again', onPressed: onRetry),
          ],
        );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9_.]')),
            _LowerCaseFormatter(),
            LengthLimitingTextInputFormatter(AppConfig.usernameMaxLength),
          ],
          onChanged: onChanged,
          decoration: appInputDecoration(
            context,
            borderColor: borderColor,
            prefixIcon: Padding(
              padding: const EdgeInsets.only(
                left: AppSpace.s3,
                right: AppSpace.s1,
              ),
              child: Text('@', style: text.titleSmall),
            ),
          ).copyWith(prefixIconConstraints: const BoxConstraints()),
        ),
        const SizedBox(height: AppSpace.s2),
        // Announced by screen readers whenever it changes.
        Semantics(liveRegion: true, child: feedback),
      ],
    );
  }
}

/// Lower-cases input as it is typed, so "Hita" becomes "hita" instead of
/// being rejected.
class _LowerCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toLowerCase());
  }
}

/// The saved links, each with a remove button, above one input and an "Add"
/// button.
class _LinksEditor extends StatelessWidget {
  const _LinksEditor({
    required this.state,
    required this.controller,
    required this.onAdd,
    required this.onRemoveAt,
    required this.onEdited,
  });

  final EditProfileState state;
  final TextEditingController controller;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemoveAt;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, link) in state.links.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s2),
            child: Material(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: Padding(
                padding: const EdgeInsets.only(left: AppSpace.s3),
                child: Row(
                  children: [
                    Icon(Icons.link_rounded, size: 18, color: colors.outline),
                    const SizedBox(width: AppSpace.s2),
                    Expanded(
                      child: Text(
                        link,
                        style: text.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () => onRemoveAt(index),
                      tooltip: 'Remove link',
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (state.canAddLink)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => onEdited(),
                  onSubmitted: (_) => onAdd(),
                  decoration: appInputDecoration(
                    context,
                    hintText: 'Paste your link here',
                    errorText: state.linkError,
                    prefixIcon: Icon(
                      Icons.link_rounded,
                      size: 18,
                      color: colors.outline,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s2),
              AppButton.quiet(label: 'Add', onPressed: onAdd),
            ],
          )
        else
          Text(
            'You can add up to ${AppConfig.maxProfileLinks} links.',
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
      ],
    );
  }
}
