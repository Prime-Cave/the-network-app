import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

export 'package:the_network_app/features/profile/domain/university.dart'
    show programmeCode;

/// Reads the API's user objects: `GET /me`, `GET /users/:id`, and the `user`
/// in `POST /auth/google`.
UserProfile userProfileFromJson(Map<String, Object?> json) {
  final email = (json['email'] as String? ?? '').toLowerCase();
  final stats = _map(json['stats']);
  final relationship = _map(json['relationship']);
  final shared = _map(json['sharedContext']);
  final intake = _map(json['intake']);
  final programme = json['programme'] as String?;
  return UserProfile(
    id: json['id']! as String,
    email: email,
    // Someone else's profile carries no email; they're at the same school.
    universityId: Universities.forEmail(email)?.id ?? Universities.alu.id,
    joinedAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    username: json['username'] as String? ?? '',
    firstName: json['firstName'] as String? ?? '',
    lastName: json['lastName'] as String? ?? '',
    photoUrl: _nonEmpty(json['image']),
    bio: json['bio'] as String? ?? '',
    programme: programme == null ? '' : programmeLabel(programme),
    intake: (json['intakeMonth'] as String?) ?? _monthOf(intake['id']),
    year: (json['year'] as num?)?.toInt(),
    countryCode: json['countryCode'] as String?,
    links: _strings(json['links']),
    interests: [
      for (final item in _list(json['interests']))
        if (item is String)
          item
        else if (item is Map && item['label'] is String)
          item['label']! as String,
    ],
    followersCount: (stats['followers'] as num?)?.toInt() ?? 0,
    followingCount: (stats['following'] as num?)?.toInt() ?? 0,
    streaksCount: (stats['streaks'] as num?)?.toInt() ?? 0,
    onboardingComplete: json['isOnboarded'] as bool? ?? false,
    isFollowedByMe: relationship['following'] as bool? ?? false,
    followsMe: relationship['followedBy'] as bool? ?? false,
    profileColor: (json['profileColor'] as num?)?.toInt() ?? 0,
    venture: _venture(json['venture']),
    sharedContext: [
      for (final item in _list(shared['contexts']))
        if (item is Map && item['label'] is String) item['label']! as String,
    ],
    usernameChangeAvailableAt: DateTime.tryParse(
      json['usernameChangeAvailableAt'] as String? ?? '',
    ),
    role: UserRole.fromApi(json['role'] as String?),
  );
}

/// Reads a user summary: a face in a list, the tray, blocked accounts.
UserSummary userSummaryFromJson(Map<String, Object?> json) {
  return UserSummary(
    id: json['id']! as String,
    username: json['username'] as String? ?? '',
    displayName: json['name'] as String? ?? '',
    photoUrl: _nonEmpty(json['image']),
  );
}

/// The app's label for a programme code, or the code itself.
String programmeLabel(String code) {
  for (final label in Universities.alu.programmes) {
    if (programmeCode(label) == code) {
      return label;
    }
  }
  return code;
}

ProfileVenture? _venture(Object? value) {
  if (value is! Map) {
    return null;
  }
  final name = value['name'];
  if (name is! String) {
    return null;
  }
  return ProfileVenture(
    id: value['id'] as String? ?? '',
    name: name,
    oneLiner: value['oneLiner'] as String? ?? '',
    stage: VentureStage.fromName(value['stage']) ?? VentureStage.idea,
    logoUrl: _nonEmpty(value['logoUrl']),
    url: _nonEmpty(value['url']),
    lookingFor: value['lookingFor'] as String? ?? '',
  );
}

/// "2025-01" from an intake id such as "BSE-2025-01".
String? _monthOf(Object? id) {
  if (id is! String || id.length < 7) {
    return null;
  }
  return id.substring(id.length - 7);
}

Map<String, Object?> _map(Object? value) {
  return value is Map<String, Object?> ? value : const {};
}

List<Object?> _list(Object? value) => value is List ? value : const [];

List<String> _strings(Object? value) {
  return value is List ? value.whereType<String>().toList() : const [];
}

String? _nonEmpty(Object? value) {
  return value is String && value.trim().isNotEmpty ? value : null;
}
