import 'package:equatable/equatable.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Who can see a club's announcements and how students join.
enum ClubPrivacy {
  /// Anyone can join straight away and read announcements.
  public('Public'),

  /// Students ask to join and an admin approves them. Announcements are for
  /// members only.
  private('Private');

  const ClubPrivacy(this.label);

  final String label;
}

/// Where the signed-in student stands with a club.
enum ClubMembership {
  none,

  /// Asked to join a private club; waiting for an admin.
  requested,
  member,

  /// Runs the club: approves requests and posts announcements. Whoever
  /// starts a club is its first admin.
  admin;

  bool get isMember => this == member || this == admin;
}

/// The kinds of club a student can start.
abstract final class ClubCategories {
  static const List<String> all = [
    'Academic',
    'Arts & Culture',
    'Career & Entrepreneurship',
    'Community & Service',
    'Faith',
    'Games & Hobbies',
    'Health & Wellness',
    'Sports',
    'Technology',
    'Other',
  ];
}

/// A student club as the signed-in user sees it.
class Club extends Equatable {
  const Club({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.privacy,
    required this.memberCount,
    required this.membership,
    required this.createdAt,
    this.pendingRequestCount = 0,
    this.conversationId,
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final ClubPrivacy privacy;
  final int memberCount;
  final ClubMembership membership;
  final DateTime createdAt;

  /// Students waiting for approval. Only admins are told; zero for others.
  final int pendingRequestCount;

  /// The club's group chat. Only members are given it.
  final String? conversationId;

  bool get isPrivate => privacy == ClubPrivacy.private;

  /// Public clubs show announcements to everyone; private clubs to members.
  bool get canSeeAnnouncements => !isPrivate || membership.isMember;

  Club copyWith({
    ClubMembership? membership,
    int? memberCount,
    int? pendingRequestCount,
    String? Function()? conversationId,
  }) {
    return Club(
      id: id,
      name: name,
      description: description,
      category: category,
      privacy: privacy,
      memberCount: memberCount ?? this.memberCount,
      membership: membership ?? this.membership,
      createdAt: createdAt,
      pendingRequestCount: pendingRequestCount ?? this.pendingRequestCount,
      conversationId: conversationId != null
          ? conversationId()
          : this.conversationId,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    category,
    privacy,
    memberCount,
    membership,
    createdAt,
    pendingRequestCount,
    conversationId,
  ];
}

/// A post from a club's admins to its members.
class ClubAnnouncement extends Equatable {
  const ClubAnnouncement({
    required this.id,
    required this.clubId,
    required this.title,
    required this.content,
    required this.author,
    required this.createdAt,
  });

  final String id;
  final String clubId;
  final String title;
  final String content;
  final UserSummary author;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, clubId, title, content, author, createdAt];
}

/// A student asking to join a private club.
class ClubJoinRequest extends Equatable {
  const ClubJoinRequest({required this.user, required this.requestedAt});

  final UserSummary user;
  final DateTime requestedAt;

  @override
  List<Object?> get props => [user, requestedAt];
}

/// The fields of the "Start a club" form, for reporting errors against.
enum ClubField { name, category, description }

/// What a student has typed into the "Start a club" form.
class ClubDraft extends Equatable {
  const ClubDraft({
    this.name = '',
    this.category,
    this.description = '',
    this.privacy = ClubPrivacy.public,
  });

  final String name;
  final String? category;
  final String description;
  final ClubPrivacy privacy;

  /// What is wrong with each field. Empty when the draft can be saved.
  Map<ClubField, String> errors() {
    final errors = <ClubField, String>{};
    final name = this.name.trim();
    if (name.isEmpty) {
      errors[ClubField.name] = 'Give the club a name.';
    } else if (name.length > AppConfig.clubNameMaxLength) {
      errors[ClubField.name] =
          'Keep the name to ${AppConfig.clubNameMaxLength} characters.';
    }
    if (category == null || !ClubCategories.all.contains(category)) {
      errors[ClubField.category] = 'Choose a category.';
    }
    final description = this.description.trim();
    if (description.isEmpty) {
      errors[ClubField.description] = 'Say what the club is about.';
    } else if (description.length > AppConfig.clubDescriptionMaxLength) {
      errors[ClubField.description] =
          'Keep the description to '
          '${AppConfig.clubDescriptionMaxLength} characters.';
    }
    return errors;
  }

  ClubDraft copyWith({
    String? name,
    String? category,
    String? description,
    ClubPrivacy? privacy,
  }) {
    return ClubDraft(
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      privacy: privacy ?? this.privacy,
    );
  }

  @override
  List<Object?> get props => [name, category, description, privacy];
}

/// Checks an announcement before it is posted. Null when it can be posted.
String? announcementError({required String title, required String content}) {
  final trimmedTitle = title.trim();
  final trimmedContent = content.trim();
  if (trimmedTitle.isEmpty) {
    return 'Give the announcement a title.';
  }
  if (trimmedTitle.length > AppConfig.announcementTitleMaxLength) {
    return 'Keep the title to ${AppConfig.announcementTitleMaxLength} '
        'characters.';
  }
  if (trimmedContent.isEmpty) {
    return 'Write the announcement first.';
  }
  if (trimmedContent.length > AppConfig.announcementMaxLength) {
    return 'Announcements can be up to ${AppConfig.announcementMaxLength} '
        'characters.';
  }
  return null;
}
