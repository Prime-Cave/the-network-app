import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_state.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// Holds the answers from every onboarding step and submits them once at the
/// end.
///
/// Steps: personal details (including intake and country), interests and
/// skills, "Do you run a venture, NGO or business?", and, for those who say
/// yes, the venture's details.
///
/// There is no username step: the account already has a username taken from
/// the student's email, and they can change it later from Edit profile. The
/// name and photo come from their Google account (spec F1); the name is only
/// asked for if Google had none.
///
/// The cubit never navigates away itself. A successful [submit] updates the
/// user's profile, the auth state picks that up through the repository's
/// update stream, and the router redirects out of onboarding.
class OnboardingCubit extends Cubit<OnboardingState> {
  OnboardingCubit({
    required ProfileRepository profileRepository,
    required String universityId,
    String firstName = '',
    String lastName = '',
    DateTime Function()? clock,
  }) : _profileRepository = profileRepository,
       _clock = clock ?? DateTime.now,
       super(
         OnboardingState(
           universityId: universityId,
           firstName: firstName,
           lastName: lastName,
         ),
       );

  final ProfileRepository _profileRepository;
  final DateTime Function() _clock;

  /// The intakes the chosen university offers, newest first.
  List<Intake> get intakeOptions =>
      Universities.byId(state.universityId)?.intakes(now: _clock()) ?? const [];

  // -- Step 1: personal details -----------------------------------------------

  /// Records the form as the user types so nothing is lost when they step
  /// back and forth.
  void detailsChanged({
    required String firstName,
    required String lastName,
    required String universityId,
    required String? programme,
    required String? intake,
    required String? countryCode,
    required String bio,
  }) {
    emit(
      state.copyWith(
        firstName: firstName,
        lastName: lastName,
        universityId: universityId,
        programme: () => programme,
        intake: () => intake,
        countryCode: () => countryCode,
        bio: bio,
      ),
    );
  }

  void continueFromDetails() {
    if (state.hasRequiredDetails) {
      emit(state.copyWith(step: OnboardingStep.interests));
    }
  }

  // -- Step 2: interests and skills -------------------------------------------

  void toggleInterest(String interest) {
    final interests = _toggled(state.interests, interest);
    emit(state.copyWith(interests: interests));
    _trayTimer?.cancel();
    _trayTimer = Timer(trayDebounce, () => _refreshTray(interests));
  }

  /// Short enough that the tray follows a tap within 300 ms (spec F2 AC).
  static const Duration trayDebounce = Duration(milliseconds: 150);
  Timer? _trayTimer;
  int _trayRequest = 0;

  Future<void> _refreshTray(Set<String> interests) async {
    final request = ++_trayRequest;
    try {
      final people = await _profileRepository.previewByInterests(
        interests.toList(),
      );
      // Drop answers that arrive after a newer tap.
      if (!isClosed && request == _trayRequest) {
        emit(state.copyWith(tray: people));
      }
    } on Failure {
      // The tray is encouragement, not a step: leave it as it was.
    }
  }

  @override
  Future<void> close() {
    _trayTimer?.cancel();
    return super.close();
  }

  void toggleSkill(String skill) {
    emit(state.copyWith(skills: _toggled(state.skills, skill)));
  }

  void continueFromInterests() {
    if (state.hasSelection) {
      emit(state.copyWith(step: OnboardingStep.ventureQuestion));
    }
  }

  Set<String> _toggled(Set<String> current, String value) {
    final next = {...current};
    if (!next.remove(value)) {
      next.add(value);
    }
    return next;
  }

  // -- Step 3: the venture question -------------------------------------------

  void answerHasVenture(bool hasVenture) {
    if (!state.isSubmitting) {
      emit(state.copyWith(hasVenture: () => hasVenture));
    }
  }

  /// "Yes" leads to the venture form; "No" finishes onboarding.
  Future<void> continueFromVentureQuestion() async {
    switch (state.hasVenture) {
      case true:
        emit(state.copyWith(step: OnboardingStep.ventureDetails));
      case false:
        await submit();
      case null:
        return;
    }
  }

  // -- Step 4: venture details ------------------------------------------------

  /// Records the venture form as the user types. Errors already shown are
  /// re-checked so they clear as soon as the field is fixed.
  void ventureChanged(VentureDraft venture) {
    emit(
      state.copyWith(
        venture: venture,
        ventureErrors: state.ventureErrors.isEmpty
            ? null
            : venture.errors(now: _clock()),
      ),
    );
  }

  // -- Navigation and submit --------------------------------------------------

  /// Goes back one step. Does nothing on the first step or while saving.
  void back() {
    if (state.isSubmitting || state.step == OnboardingStep.details) {
      return;
    }
    emit(state.copyWith(step: OnboardingStep.values[state.step.index - 1]));
  }

  Future<void> submit() async {
    final programme = state.programme;
    final intake = state.intake;
    final countryCode = state.countryCode;
    final hasVenture = state.hasVenture;
    if (state.isSubmitting ||
        !state.hasRequiredDetails ||
        !state.hasSelection ||
        programme == null ||
        intake == null ||
        countryCode == null ||
        hasVenture == null) {
      return;
    }
    if (hasVenture) {
      final errors = state.venture.errors(now: _clock());
      if (errors.isNotEmpty) {
        emit(state.copyWith(ventureErrors: errors));
        return;
      }
    }

    emit(
      state.copyWith(
        submitStatus: SubmitStatus.submitting,
        submitFailure: () => null,
      ),
    );
    try {
      await _profileRepository.completeOnboarding(
        OnboardingData(
          firstName: state.firstName.trim(),
          lastName: state.lastName.trim(),
          universityId: state.universityId,
          programme: programme,
          intake: intake,
          countryCode: countryCode,
          bio: state.bio.trim(),
          interests: state.interests.toList(),
          skills: state.skills.toList(),
          venture: hasVenture ? state.venture : null,
        ),
      );
      if (isClosed) {
        return;
      }
      emit(state.copyWith(submitStatus: SubmitStatus.success));
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          submitStatus: SubmitStatus.failure,
          submitFailure: () => asFailure(error),
        ),
      );
    }
  }
}
