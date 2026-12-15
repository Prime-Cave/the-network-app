import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_state.dart';
import 'package:the_network_app/features/onboarding/presentation/widgets/onboarding_header.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/presentation/widgets/origin_fields.dart';

/// Step 1: university, programme, intake, country and bio. The name and
/// photo come from the student's Google account, so the step only shows
/// them, and asks for a name only if Google had none. Also tells the student
/// the username their account was given.
///
/// Back returns to sign-in, so a student can switch Google accounts.
class DetailsStep extends StatefulWidget {
  const DetailsStep({super.key});

  @override
  State<DetailsStep> createState() => _DetailsStepState();
}

class _DetailsStepState extends State<DetailsStep> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _bio;
  late String _universityId;
  String? _programme;
  String? _intake;
  String? _countryCode;
  bool _showProgrammeError = false;
  bool _showIntakeError = false;
  bool _showCountryError = false;

  /// True only when Google gave no first name.
  late final bool _askName;

  @override
  void initState() {
    super.initState();
    final account = context.read<AuthCubit>().state.userOrNull;
    _askName = (account?.firstName ?? '').trim().isEmpty;
    // Restores the form when the user comes back from another step.
    final draft = context.read<OnboardingCubit>().state;
    _firstName = TextEditingController(text: draft.firstName);
    _lastName = TextEditingController(text: draft.lastName);
    _bio = TextEditingController(text: draft.bio);
    // The Network is ALU-only, so there's no picker (design audit item
    // 17); the id is still sent with the profile.
    _universityId = Universities.byId(draft.universityId) == null
        ? Universities.alu.id
        : draft.universityId;
    _programme = draft.programme;
    _intake = draft.intake;
    _countryCode = draft.countryCode;
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _bio.dispose();
    super.dispose();
  }

  /// Mirrors the form into the cubit on every change, so the draft survives
  /// stepping back and forth.
  void _syncDraft() {
    context.read<OnboardingCubit>().detailsChanged(
      firstName: _firstName.text,
      lastName: _lastName.text,
      universityId: _universityId,
      programme: _programme,
      intake: _intake,
      countryCode: _countryCode,
      bio: _bio.text,
    );
  }

  void _onProgrammeChanged(String programme) {
    setState(() {
      _programme = programme;
      _showProgrammeError = false;
    });
    _syncDraft();
  }

  void _onIntakeChanged(String intake) {
    setState(() {
      _intake = intake;
      _showIntakeError = false;
    });
    _syncDraft();
  }

  void _onCountryChanged(String countryCode) {
    setState(() {
      _countryCode = countryCode;
      _showCountryError = false;
    });
    _syncDraft();
  }

  void _continue() {
    final isFormValid = _formKey.currentState?.validate() ?? false;
    final hasProgramme = _programme != null;
    final hasIntake = _intake != null;
    final hasCountry = _countryCode != null;
    setState(() {
      _showProgrammeError = !hasProgramme;
      _showIntakeError = !hasIntake;
      _showCountryError = !hasCountry;
    });
    if (!isFormValid || !hasProgramme || !hasIntake || !hasCountry) {
      return;
    }
    FocusScope.of(context).unfocus();
    _syncDraft();
    context.read<OnboardingCubit>().continueFromDetails();
  }

  @override
  Widget build(BuildContext context) {
    final university = Universities.byId(_universityId);
    final user = context.read<AuthCubit>().state.userOrNull;
    final avatarSeed = user?.id ?? '';
    final photoUrl = user?.photoUrl;
    final username = user?.username ?? '';
    final intakeOptions = context.read<OnboardingCubit>().intakeOptions;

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
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BlocSelector<OnboardingCubit, OnboardingState, int>(
                    selector: (state) => state.totalSteps,
                    builder: (context, total) => OnboardingHeader(
                      title: 'Personal details',
                      step: 1,
                      totalSteps: total,
                      // Back to sign-in, to use a different account.
                      onBack: () => context.read<AuthCubit>().signOut(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpace.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (username.isNotEmpty)
                          Text(
                            'Your username is @$username. You can change it '
                            'later from Edit profile.',
                            style: context.textStyles.bodyMedium?.copyWith(
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                        const SizedBox(height: AppSpace.s5),
                        Center(
                          // Google's photo, or the first initial (previewed
                          // as it is typed when Google had no name).
                          child: ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _firstName,
                            builder: (context, value, child) {
                              final name = value.text.trim();
                              return ExcludeSemantics(
                                child: TiltedAvatar(
                                  userId: avatarSeed,
                                  name: name,
                                  photoUrl: photoUrl,
                                  size: 100,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: AppSpace.s4),
                        if (!_askName)
                          Center(
                            child: Text(
                              user?.displayName ?? '',
                              style: context.textStyles.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        if (_askName) ...[
                          const SizedBox(height: AppSpace.s3),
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
                                    autofillHints: const [
                                      AutofillHints.givenName,
                                    ],
                                    onChanged: (_) => _syncDraft(),
                                    validator: (value) =>
                                        Validators.requiredName(
                                          value,
                                          fieldName: 'first name',
                                        ),
                                    decoration: appInputDecoration(
                                      context,
                                      hintText: 'First name',
                                    ),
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
                                    autofillHints: const [
                                      AutofillHints.familyName,
                                    ],
                                    onChanged: (_) => _syncDraft(),
                                    validator: (value) =>
                                        Validators.requiredName(
                                          value,
                                          fieldName: 'last name',
                                        ),
                                    decoration: appInputDecoration(
                                      context,
                                      hintText: 'Last name',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: AppSpace.s5),
                        LabeledField(
                          label: 'Program of study',
                          child: SelectField(
                            title: 'Program of study',
                            hint: 'Select your program of study',
                            options: university?.programmes ?? const [],
                            value: _programme,
                            onChanged: _onProgrammeChanged,
                            errorText: _showProgrammeError
                                ? 'Choose your program of study.'
                                : null,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s5),
                        LabeledField(
                          label: 'Intake',
                          child: IntakeSelectField(
                            options: intakeOptions,
                            value: _intake,
                            onChanged: _onIntakeChanged,
                            errorText: _showIntakeError
                                ? 'Choose your intake.'
                                : null,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s5),
                        LabeledField(
                          label: 'Country',
                          child: CountrySelectField(
                            value: _countryCode,
                            onChanged: _onCountryChanged,
                            errorText: _showCountryError
                                ? 'Choose the country you are from.'
                                : null,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpace.s1),
                          child: Text(
                            "You'll join a group chat with students from your "
                            'country.',
                            style: context.textStyles.bodySmall?.copyWith(
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s5),
                        LabeledField(
                          label: 'Bio',
                          child: TextFormField(
                            controller: _bio,
                            minLines: 3,
                            maxLines: 5,
                            maxLength: AppConfig.bioMaxLength,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (_) => _syncDraft(),
                            validator: Validators.bio,
                            decoration: appInputDecoration(
                              context,
                              hintText: 'Write anything here',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
            label: 'Next: interests',
            icon: Icons.chevron_right_rounded,
            onPressed: _continue,
          ),
        ),
      ],
    );
  }
}
