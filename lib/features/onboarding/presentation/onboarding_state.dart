import 'package:equatable/equatable.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/onboarding/domain/onboarding_catalog.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// The onboarding steps, in order. [ventureDetails] is only visited by
/// students who say they run a venture.
enum OnboardingStep { details, interests, ventureQuestion, ventureDetails }

enum SubmitStatus { idle, submitting, success, failure }

class OnboardingState extends Equatable {
  const OnboardingState({
    required this.universityId,
    this.step = OnboardingStep.details,
    this.firstName = '',
    this.lastName = '',
    this.programme,
    this.intake,
    this.countryCode,
    this.bio = '',
    this.interests = const {},
    this.tray = const [],
    this.skills = const {},
    this.hasVenture,
    this.venture = const VentureDraft(),
    this.ventureErrors = const {},
    this.submitStatus = SubmitStatus.idle,
    this.submitFailure,
  });

  final OnboardingStep step;

  final String firstName;
  final String lastName;
  final String universityId;
  final String? programme;

  /// Intake id, such as "2025-09".
  final String? intake;

  /// ISO country code, such as "NG".
  final String? countryCode;
  final String bio;

  final Set<String> interests;

  /// Up to 4 students who share a picked interest (spec F2's live tray).
  final List<UserSummary> tray;
  final Set<String> skills;

  /// The answer to "Do you run a venture, NGO or business?". Null until the
  /// student answers.
  final bool? hasVenture;
  final VentureDraft venture;

  /// Problems with [venture], shown once the student tries to finish.
  final Map<VentureField, String> ventureErrors;

  final SubmitStatus submitStatus;
  final Failure? submitFailure;

  bool get hasRequiredDetails =>
      // Google accounts always have a first name but not always a last one.
      firstName.trim().isNotEmpty &&
      programme != null &&
      intake != null &&
      countryCode != null;

  /// Three interests are needed to move on (spec F2).
  bool get hasSelection => interests.length >= OnboardingCatalog.minInterests;

  /// How many more interests to pick before moving on.
  int get interestsMissing {
    final missing = OnboardingCatalog.minInterests - interests.length;
    return missing < 0 ? 0 : missing;
  }

  /// Students with a venture have one more step to fill in.
  int get totalSteps => hasVenture == true ? 4 : 3;

  /// The 1-based position of [step], for the "Step 2 of 3" badge.
  int get stepNumber => step.index + 1;

  bool get isSubmitting =>
      submitStatus == SubmitStatus.submitting ||
      submitStatus == SubmitStatus.success;

  /// Nullable fields take a getter so they can be reset to null:
  /// `copyWith(programme: () => null)`.
  OnboardingState copyWith({
    OnboardingStep? step,
    String? firstName,
    String? lastName,
    String? universityId,
    String? Function()? programme,
    String? Function()? intake,
    String? Function()? countryCode,
    String? bio,
    Set<String>? interests,
    List<UserSummary>? tray,
    Set<String>? skills,
    bool? Function()? hasVenture,
    VentureDraft? venture,
    Map<VentureField, String>? ventureErrors,
    SubmitStatus? submitStatus,
    Failure? Function()? submitFailure,
  }) {
    return OnboardingState(
      step: step ?? this.step,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      universityId: universityId ?? this.universityId,
      programme: programme != null ? programme() : this.programme,
      intake: intake != null ? intake() : this.intake,
      countryCode: countryCode != null ? countryCode() : this.countryCode,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      tray: tray ?? this.tray,
      skills: skills ?? this.skills,
      hasVenture: hasVenture != null ? hasVenture() : this.hasVenture,
      venture: venture ?? this.venture,
      ventureErrors: ventureErrors ?? this.ventureErrors,
      submitStatus: submitStatus ?? this.submitStatus,
      submitFailure: submitFailure != null
          ? submitFailure()
          : this.submitFailure,
    );
  }

  @override
  List<Object?> get props => [
    step,
    firstName,
    lastName,
    universityId,
    programme,
    intake,
    countryCode,
    bio,
    interests,
    tray,
    skills,
    hasVenture,
    venture,
    ventureErrors,
    submitStatus,
    submitFailure,
  ];
}
