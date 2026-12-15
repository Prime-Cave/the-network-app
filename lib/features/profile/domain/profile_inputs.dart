import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// Everything collected by the onboarding steps.
class OnboardingData extends Equatable {
  const OnboardingData({
    required this.firstName,
    required this.lastName,
    required this.universityId,
    required this.programme,
    required this.intake,
    required this.countryCode,
    required this.bio,
    required this.interests,
    required this.skills,
    this.year = 1,
    this.venture,
  });

  final String firstName;
  final String lastName;
  final String universityId;
  final String programme;

  /// Intake id, such as "2025-09".
  final String intake;

  /// ISO country code. Decides which country group the student joins.
  final String countryCode;
  final String bio;
  final List<String> interests;
  final List<String> skills;

  /// Year of study, 1 to 4.
  final int year;

  /// The student's venture, NGO or business, if they said they have one.
  final VentureDraft? venture;

  @override
  List<Object?> get props => [
    firstName,
    lastName,
    universityId,
    programme,
    intake,
    countryCode,
    bio,
    interests,
    skills,
    year,
    venture,
  ];
}

/// The fields a user can change from the edit-profile screen.
class ProfileUpdate extends Equatable {
  const ProfileUpdate({
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.universityId,
    required this.programme,
    required this.bio,
    required this.links,
    this.intake,
    this.countryCode,
  });

  /// Send the current username to leave it unchanged.
  final String username;
  final String firstName;
  final String lastName;
  final String universityId;
  final String programme;
  final String bio;
  final List<String> links;

  /// Null leaves the intake unchanged.
  final String? intake;

  /// Null leaves the country unchanged. A new country moves the student to
  /// that country's group.
  final String? countryCode;

  @override
  List<Object?> get props => [
    username,
    firstName,
    lastName,
    universityId,
    programme,
    bio,
    links,
    intake,
    countryCode,
  ];
}
