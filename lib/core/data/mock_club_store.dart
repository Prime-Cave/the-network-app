import 'dart:async';

import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_chat_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';

/// A stored club.
class ClubRecord {
  ClubRecord({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.privacy,
    required this.createdAt,
    Map<String, ClubMembership>? members,
    Map<String, DateTime>? requests,
  }) : members = members ?? {},
       requests = requests ?? {};

  final String id;
  final String name;
  final String description;
  final String category;
  final ClubPrivacy privacy;
  final DateTime createdAt;

  /// user id -> [ClubMembership.member] or [ClubMembership.admin].
  final Map<String, ClubMembership> members;

  /// user id -> when they asked to join, in the order they asked.
  final Map<String, DateTime> requests;

  int get adminCount =>
      members.values.where((role) => role == ClubMembership.admin).length;
}

/// A stored club announcement.
class AnnouncementRecord {
  AnnouncementRecord({
    required this.id,
    required this.clubId,
    required this.authorId,
    required this.title,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String clubId;
  final String authorId;
  final String title;
  final String content;
  final DateTime createdAt;
}

/// The clubs part of the in-memory backend: clubs, who is in them, who is
/// waiting to join, and announcements.
///
/// Every club has a group chat. Its members are the club's members, worked
/// out here rather than stored by the chat.
class MockClubStore {
  MockClubStore(this._backend);

  final MockBackend _backend;

  final List<ClubRecord> clubs = [];
  final List<AnnouncementRecord> announcements = [];

  int _createdClubs = 0;
  int _createdAnnouncements = 0;

  final StreamController<String> _changes =
      StreamController<String>.broadcast();
  final StreamController<String> _membershipChanges =
      StreamController<String>.broadcast();

  /// The id of every club whose details, members or requests changed.
  Stream<String> get changes => _changes.stream;

  /// The id of every student who joined or left a club, so their chat list
  /// can gain or lose the club's group.
  Stream<String> get membershipChanges => _membershipChanges.stream;

  ClubRecord? find(String clubId) {
    for (final record in clubs) {
      if (record.id == clubId) {
        return record;
      }
    }
    return null;
  }

  ClubRecord require(String clubId) {
    final record = find(clubId);
    if (record == null) {
      throw const NotFoundFailure('That club no longer exists.');
    }
    return record;
  }

  ClubMembership membershipOf(ClubRecord record, String userId) {
    final role = record.members[userId];
    if (role != null) {
      return role;
    }
    return record.requests.containsKey(userId)
        ? ClubMembership.requested
        : ClubMembership.none;
  }

  bool isMember(String clubId, String userId) {
    final record = find(clubId);
    return record != null && membershipOf(record, userId).isMember;
  }

  bool isNameTaken(String name) {
    final needle = name.trim().toLowerCase();
    return clubs.any((club) => club.name.toLowerCase() == needle);
  }

  /// The club in [record] as [viewerId] sees it.
  Club clubFor(ClubRecord record, {required String viewerId}) {
    final membership = membershipOf(record, viewerId);
    return Club(
      id: record.id,
      name: record.name,
      description: record.description,
      category: record.category,
      privacy: record.privacy,
      memberCount: record.members.length,
      membership: membership,
      createdAt: record.createdAt,
      pendingRequestCount: membership == ClubMembership.admin
          ? record.requests.length
          : 0,
      conversationId: membership.isMember
          ? MockChatStore.clubGroupIdFor(record.id)
          : null,
    );
  }

  ClubAnnouncement announcementFor(AnnouncementRecord record) {
    return ClubAnnouncement(
      id: record.id,
      clubId: record.clubId,
      title: record.title,
      content: record.content,
      author: _backend.requireUser(record.authorId).toSummary(),
      createdAt: record.createdAt,
    );
  }

  /// Stores a club from an already validated [draft], with [ownerId] as its
  /// admin, and opens its group chat.
  ClubRecord add(String ownerId, ClubDraft draft) {
    _createdClubs += 1;
    final record = ClubRecord(
      id: 'cl_new_$_createdClubs',
      name: draft.name.trim(),
      description: draft.description.trim(),
      category: draft.category!,
      privacy: draft.privacy,
      createdAt: _backend.clock(),
      members: {ownerId: ClubMembership.admin},
    );
    clubs.add(record);
    _backend.chat.clubGroup(record.id);
    _changes.add(record.id);
    _membershipChanges.add(ownerId);
    return record;
  }

  /// Makes [userId] a member, taking away any request they had open.
  void addMember(ClubRecord record, String userId) {
    record.requests.remove(userId);
    record.members[userId] = ClubMembership.member;
    _changes.add(record.id);
    _membershipChanges.add(userId);
  }

  void addRequest(ClubRecord record, String userId) {
    record.requests[userId] = _backend.clock();
    _changes.add(record.id);
  }

  void removeRequest(ClubRecord record, String userId) {
    record.requests.remove(userId);
    _changes.add(record.id);
  }

  void removeMember(ClubRecord record, String userId) {
    record.members.remove(userId);
    _changes.add(record.id);
    _membershipChanges.add(userId);
  }

  AnnouncementRecord addAnnouncement({
    required String clubId,
    required String authorId,
    required String title,
    required String content,
  }) {
    _createdAnnouncements += 1;
    final record = AnnouncementRecord(
      id: 'an_new_$_createdAnnouncements',
      clubId: clubId,
      authorId: authorId,
      title: title,
      content: content,
      createdAt: _backend.clock(),
    );
    announcements.add(record);
    return record;
  }

  Future<void> dispose() async {
    await _changes.close();
    await _membershipChanges.close();
  }

  // ---------------------------------------------------------------------------
  // Seed data
  // ---------------------------------------------------------------------------

  void seed() {
    final now = _backend.clock();
    const me = MockBackend.demoUserId;
    const admin = ClubMembership.admin;
    const member = ClubMembership.member;

    clubs.addAll([
      ClubRecord(
        id: 'cl_coding',
        name: 'Coding Club',
        description:
            'Weekly build nights, pair programming and a hackathon every '
            'term. All levels welcome, bring a laptop.',
        category: 'Technology',
        privacy: ClubPrivacy.public,
        createdAt: now.subtract(const Duration(days: 120)),
        members: {'u_kenny': admin, me: member, 'u_shola': member},
      ),
      ClubRecord(
        id: 'cl_debate',
        name: 'Debate Society',
        description:
            'British Parliamentary debates on Thursdays. We travel to two '
            'inter-university tournaments a year.',
        category: 'Academic',
        privacy: ClubPrivacy.public,
        createdAt: now.subtract(const Duration(days: 200)),
        members: {'u_maria': admin, 'u_kennys': member},
      ),
      ClubRecord(
        id: 'cl_founders',
        name: 'Founders Circle',
        description:
            'A small group of student founders who share numbers, '
            'setbacks and introductions. Members only.',
        category: 'Career & Entrepreneurship',
        privacy: ClubPrivacy.private,
        createdAt: now.subtract(const Duration(days: 90)),
        members: {'u_shola': admin, 'u_maria': member},
        requests: {'u_kennys': now.subtract(const Duration(days: 1))},
      ),
      ClubRecord(
        id: 'cl_photo',
        name: 'Photography Club',
        description:
            'Photo walks around the city, editing sessions and an end of '
            'year exhibition.',
        category: 'Arts & Culture',
        privacy: ClubPrivacy.private,
        createdAt: now.subtract(const Duration(days: 60)),
        members: {me: admin, 'u_kenny': member},
        requests: {'u_maria': now.subtract(const Duration(hours: 6))},
      ),
    ]);
    for (final club in clubs) {
      _backend.chat.clubGroup(club.id);
    }

    void announce(
      String clubId,
      String authorId,
      String title,
      String content,
      Duration ago,
    ) {
      announcements.add(
        AnnouncementRecord(
          id: 'an_${announcements.length + 1}',
          clubId: clubId,
          authorId: authorId,
          title: title,
          content: content,
          createdAt: now.subtract(ago),
        ),
      );
    }

    announce(
      'cl_coding',
      'u_kenny',
      'Hackathon sign-ups are open',
      'Teams of up to four. Sign up on the event page and say what you want '
          'to build in the comments.',
      const Duration(days: 2),
    );
    announce(
      'cl_coding',
      'u_kenny',
      'No build night this week',
      'The lab is booked for exams. See you next Tuesday.',
      const Duration(days: 9),
    );
    announce(
      'cl_founders',
      'u_shola',
      'Pitch night: send your decks',
      'Five minutes each, then questions. Send your deck by Friday.',
      const Duration(days: 3),
    );
    announce(
      'cl_photo',
      me,
      'Photo walk on Saturday',
      'Meet at the main gate at 8:00. Phones are fine, no camera needed.',
      const Duration(days: 1),
    );
  }
}
