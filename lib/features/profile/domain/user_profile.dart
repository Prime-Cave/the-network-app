import 'package:equatable/equatable.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// What the account may do. Moderators and admins see the moderation
/// screens (spec F13.3).
enum UserRole {
  student,
  moderator,
  admin;

  static UserRole fromApi(String? name) =>
      values.where((r) => r.name == name).firstOrNull ?? student;
}

/// A student's full profile.
class UserProfile extends Equatable {
  const UserProfile({
    required this.id,
    required this.email,
    required this.universityId,
    required this.joinedAt,
    this.username = '',
    this.firstName = '',
    this.lastName = '',
    this.photoUrl,
    this.bio = '',
    this.programme = '',
    this.location,
    this.intake,
    this.countryCode,
    this.ventures = const [],
    this.links = const [],
    this.interests = const [],
    this.skills = const [],
    this.followersCount = 0,
    this.followingCount = 0,
    this.usernameChangeCount = 0,
    this.lastUsernameChangeAt,
    this.onboardingComplete = false,
    this.isFollowedByMe = false,
    this.followsMe = false,
    this.profileColor = 0,
    this.year,
    this.venture,
    this.sharedContext = const [],
    this.streaksCount = 0,
    this.usernameChangeAvailableAt,
    this.role = UserRole.student,
  });

  final String id;
  final String email;
  final String universityId;
  final DateTime joinedAt;

  /// Assigned from the email address when the account is created, and
  /// changeable later from Edit profile.
  final String username;
  final String firstName;
  final String lastName;

  /// The profile photo. Taken from Google at sign-up (spec F1); the student
  /// can change it later.
  final String? photoUrl;
  final String bio;
  final String programme;
  final String? location;

  /// The intake id, such as "2025-09". See `Intake`.
  final String? intake;

  /// ISO country code, such as "NG". See `Countries`.
  final String? countryCode;

  /// The ventures, NGOs and businesses this student runs.
  final List<VentureSummary> ventures;

  final List<String> links;
  final List<String> interests;
  final List<String> skills;
  final int followersCount;
  final int followingCount;
  final int usernameChangeCount;
  final DateTime? lastUsernameChangeAt;
  final bool onboardingComplete;

  /// Whether the signed-in user follows this profile. Always false on the
  /// signed-in user's own profile.
  final bool isFollowedByMe;

  /// Whether this student follows the signed-in user.
  final bool followsMe;

  /// One of the 12 `person-*` colours, 1 to 12 (spec F8). 0 when not set:
  /// the app then picks one from the id.
  final int profileColor;

  /// Year of study, 1 to 4.
  final int? year;

  /// The venture card (spec F18).
  final ProfileVenture? venture;

  /// Why you might know each other, strongest first: "You were both at
  /// Debate night", "You both like Football and Design". Empty on your own
  /// profile and when nothing is shared.
  final List<String> sharedContext;

  /// Active chat streaks. Shown only on your own profile.
  final int streaksCount;

  /// When the username can next change (30-day rule); null if now.
  final DateTime? usernameChangeAvailableAt;

  /// Only on your own profile; others read as [UserRole.student].
  final UserRole role;

  /// Sees the moderation queue and the feedback inbox.
  bool get isModerator => role != UserRole.student;

  String get displayName => '$firstName $lastName'.trim();

  /// "BSE · Year 2" for the badge beside the avatar (spec F8); empty when
  /// neither is known.
  String get programmeBadge => [
    if (programme.isNotEmpty) programmeCode(programme),
    if (year case final y?) 'Year $y',
  ].join(' · ');

  /// The link "Share profile" sends.
  String get shareLink =>
      '${AppConfig.shareLinkBase}/u/${Uri.encodeComponent(username)}';

  UserSummary toSummary() {
    return UserSummary(
      id: id,
      username: username,
      displayName: displayName,
      photoUrl: photoUrl,
    );
  }

  UserProfile copyWith({
    String? username,
    String? firstName,
    String? lastName,
    String? photoUrl,
    String? bio,
    String? universityId,
    String? programme,
    String? location,
    String? intake,
    String? countryCode,
    List<VentureSummary>? ventures,
    List<String>? links,
    List<String>? interests,
    List<String>? skills,
    int? followersCount,
    int? followingCount,
    int? usernameChangeCount,
    DateTime? lastUsernameChangeAt,
    bool? onboardingComplete,
    bool? isFollowedByMe,
    bool? followsMe,
    int? profileColor,
    int? year,
    ProfileVenture? Function()? venture,
    List<String>? sharedContext,
    int? streaksCount,
    UserRole? role,
  }) {
    return UserProfile(
      id: id,
      email: email,
      joinedAt: joinedAt,
      usernameChangeCount: usernameChangeCount ?? this.usernameChangeCount,
      lastUsernameChangeAt: lastUsernameChangeAt ?? this.lastUsernameChangeAt,
      universityId: universityId ?? this.universityId,
      username: username ?? this.username,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      photoUrl: photoUrl ?? this.photoUrl,
      bio: bio ?? this.bio,
      programme: programme ?? this.programme,
      location: location ?? this.location,
      intake: intake ?? this.intake,
      countryCode: countryCode ?? this.countryCode,
      ventures: ventures ?? this.ventures,
      links: links ?? this.links,
      interests: interests ?? this.interests,
      skills: skills ?? this.skills,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      isFollowedByMe: isFollowedByMe ?? this.isFollowedByMe,
      followsMe: followsMe ?? this.followsMe,
      profileColor: profileColor ?? this.profileColor,
      year: year ?? this.year,
      venture: venture != null ? venture() : this.venture,
      sharedContext: sharedContext ?? this.sharedContext,
      streaksCount: streaksCount ?? this.streaksCount,
      usernameChangeAvailableAt: usernameChangeAvailableAt,
      role: role ?? this.role,
    );
  }

  @override
  List<Object?> get props => [
    id,
    email,
    universityId,
    joinedAt,
    username,
    firstName,
    lastName,
    photoUrl,
    bio,
    programme,
    location,
    intake,
    countryCode,
    ventures,
    links,
    interests,
    skills,
    followersCount,
    followingCount,
    usernameChangeCount,
    lastUsernameChangeAt,
    onboardingComplete,
    isFollowedByMe,
    followsMe,
    profileColor,
    year,
    venture,
    sharedContext,
    streaksCount,
    usernameChangeAvailableAt,
    role,
  ];
}
