import 'dart:async';

import 'package:the_network_app/core/analytics/analytics_sinks.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_chat_store.dart';
import 'package:the_network_app/core/data/mock_club_store.dart';
import 'package:the_network_app/core/data/mock_event_store.dart';
import 'package:the_network_app/core/data/mock_people_store.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/utils/username.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/settings/domain/app_settings.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// A stored post. Likes and hides are kept per user so the same record can
/// be rendered for any viewer.
class PostRecord {
  PostRecord({
    required this.id,
    required this.authorId,
    required this.text,
    required this.createdAt,
    this.intentId,
    this.hasPhoto = false,
    this.photoAlt,
    this.eventId,
    this.status = PostStatus.published,
    this.baseLikeCount = 0,
    Set<String>? likedBy,
  }) : likedBy = likedBy ?? <String>{};

  final String id;
  final String authorId;
  final String text;
  final DateTime createdAt;
  final String? intentId;

  /// The mock keeps no photo bytes; the card shows a placeholder.
  final bool hasPhoto;

  /// The photo's description, as the author wrote it.
  final String? photoAlt;

  /// The event in [MockEventStore] a Going to or Event post carries.
  final String? eventId;
  PostStatus status;

  /// Likes from people who are not in the seeded user list.
  final int baseLikeCount;
  final Set<String> likedBy;

  /// Who chose "Hide this post".
  final Set<String> hiddenBy = <String>{};

  /// Its author turned comments off.
  bool commentsOff = false;
}

/// A public comment under a post.
class CommentRecord {
  CommentRecord({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String postId;
  final String authorId;
  final String text;
  final DateTime createdAt;

  /// Deleted by its author or the post's author, or removed by a moderator.
  bool removed = false;
}

/// The intent tags, as the server's catalog has them (spec F4).
const List<PostIntent> mockIntents = [
  PostIntent(
    id: 'looking_for',
    label: 'Looking for',
    lead: 'Looking for…',
    placeholder: 'A designer for a fintech idea, 5 hours a week',
  ),
  PostIntent(
    id: 'working_on',
    label: 'Working on',
    lead: 'Working on…',
    placeholder: 'A budgeting app for students. Feedback welcome',
  ),
  PostIntent(
    id: 'going_to',
    label: 'Going to',
    lead: 'Going to…',
    placeholder: 'Debate night on Thursday. Who else is coming?',
  ),
  PostIntent(
    id: 'asking',
    label: 'Asking',
    lead: 'Asking…',
    placeholder: 'Where do you print posters near campus?',
  ),
  PostIntent(
    id: 'study_buddy',
    label: 'Study buddy',
    lead: 'Looking for a study buddy…',
    placeholder: 'Statistics, two evenings a week in the library',
  ),
  PostIntent(
    id: 'event',
    label: 'Event',
    lead: 'Event…',
    placeholder: 'Photowalk around campus, Saturday 9am',
  ),
  PostIntent(
    id: 'opportunity',
    label: 'Opportunity',
    lead: 'Opportunity…',
    placeholder: 'Paid internship at a startup, applications close Friday',
  ),
  PostIntent(
    id: 'hiring',
    label: 'Hiring',
    lead: 'Hiring…',
    placeholder: 'A part-time video editor for our club',
  ),
  PostIntent(
    id: 'selling',
    label: 'Selling',
    lead: 'Selling…',
    placeholder: 'A desk lamp, barely used',
  ),
  PostIntent(
    id: 'ride_share',
    label: 'Ride share',
    lead: 'Ride share…',
    placeholder: 'Going to town at 5pm, two seats free',
  ),
  PostIntent(
    id: 'lost_and_found',
    label: 'Lost and found',
    lead: 'Lost and found…',
    placeholder: 'Found a blue water bottle in the dining hall',
  ),
  PostIntent(
    id: 'win',
    label: 'Win',
    lead: 'A win…',
    placeholder: 'Our team made the hackathon final!',
  ),
];

/// A stored venture. The owner is kept by id so a username change shows up
/// everywhere the venture does.
class VentureRecord {
  VentureRecord({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.type,
    required this.category,
    required this.description,
    required this.createdAt,
    this.mission = '',
    this.location = '',
    this.website,
    this.email,
    this.phone,
    this.yearEstablished,
    this.socialLinks = const [],
  });

  final String id;
  final String ownerId;
  final String name;
  final VentureType type;
  final String category;
  final String description;
  final DateTime createdAt;
  final String mission;
  final String location;
  final String? website;
  final String? email;
  final String? phone;
  final int? yearEstablished;
  final List<String> socialLinks;
}

/// An in-memory stand-in for a real server.
///
/// All mock repositories share one instance, so a change made through one
/// (following someone, liking a post) is visible through the others. Nothing
/// is written to disk: data resets when the app restarts.
class MockBackend {
  MockBackend({
    this.latency = const Duration(milliseconds: 400),
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now {
    _seed();
    clubs.seed();
    events.seed();
    chat.seed();
    safety.seed();
  }

  /// The seeded account with sample posts, followers and notifications.
  static const String demoUserId = 'u_hita';
  static const String demoEmail = 'hita_poppa@alustudent.com';

  /// Artificial delay applied to every call so loading states are visible.
  final Duration latency;
  final DateTime Function() clock;

  /// When true, every call fails with [NetworkFailure]. Tests flip this to
  /// exercise offline handling.
  bool offline = false;

  final Map<String, UserProfile> users = {};
  final Map<String, Set<String>> following = {};

  /// Who each student has blocked, newest last.
  final Map<String, List<String>> blocked = {};

  /// Students whose profile checklist was once complete (spec F8.3).
  final Set<String> checklistDone = {};
  final List<PostRecord> posts = [];

  /// Public comments under posts, oldest first.
  final List<CommentRecord> comments = [];
  final List<VentureRecord> ventures = [];
  final Map<String, List<AppNotification>> notifications = {};
  final Map<String, List<String>> recentSearches = {};
  AppSettings settings = const AppSettings();
  String? currentUserId;

  /// Conversations and messages.
  late final MockChatStore chat = MockChatStore(this);

  /// Clubs, their members and announcements.
  late final MockClubStore clubs = MockClubStore(this);

  /// Events, who is going and their comments.
  late final MockEventStore events = MockEventStore(this);

  /// Intros, Find and QR codes.
  late final MockPeopleStore people = MockPeopleStore(this);

  /// Reports, moderation, feedback and nudges.
  late final MockSafetyStore safety = MockSafetyStore(this);

  /// Compass conversations, by student, oldest first (spec F12).
  final Map<String, List<CompassTurn>> compassHistory = {};

  /// Pilot analytics the app sent (spec §8).
  final MemoryAnalyticsSink analyticsSink = MemoryAnalyticsSink();

  /// Other students who turned "Show me in People and Find" off. The
  /// signed-in student's own switch lives in [settings].
  final Set<String> discoveryOff = {};

  bool discoveryOn(String userId) => userId == currentUserId
      ? settings.discoveryOn
      : !discoveryOff.contains(userId);

  int _createdUsers = 0;
  int _createdVentures = 0;

  final StreamController<UserProfile> _profileUpdates =
      StreamController<UserProfile>.broadcast();
  final StreamController<Post> _postUpdates =
      StreamController<Post>.broadcast();
  final StreamController<Venture> _ventureUpdates =
      StreamController<Venture>.broadcast();

  Stream<UserProfile> get profileUpdates => _profileUpdates.stream;
  Stream<Post> get postUpdates => _postUpdates.stream;
  Stream<Venture> get ventureUpdates => _ventureUpdates.stream;

  /// Simulates the round trip to a server.
  Future<void> simulateCall() async {
    await Future<void>.delayed(latency);
    if (offline) {
      throw const NetworkFailure();
    }
  }

  UserProfile requireCurrentUser() {
    final id = currentUserId;
    final user = id == null ? null : users[id];
    if (user == null) {
      throw const UnauthorizedFailure();
    }
    return user;
  }

  UserProfile requireUser(String userId) {
    final user = users[userId];
    if (user == null) {
      throw const NotFoundFailure('That profile no longer exists.');
    }
    return user;
  }

  PostRecord requirePost(String postId) {
    for (final record in posts) {
      if (record.id == postId) {
        return record;
      }
    }
    throw const NotFoundFailure('That post no longer exists.');
  }

  bool isFollowing(String followerId, String followeeId) {
    return following[followerId]?.contains(followeeId) ?? false;
  }

  /// Whether either of [a] and [b] has blocked the other.
  bool isBlockedEitherWay(String a, String b) {
    return (blocked[a]?.contains(b) ?? false) ||
        (blocked[b]?.contains(a) ?? false);
  }

  bool isUsernameTaken(String username, {String? exceptUserId}) {
    return users.values.any(
      (user) => user.username == username && user.id != exceptUserId,
    );
  }

  /// The profile for [userId] as the signed-in user sees it.
  UserProfile profileFor(String userId) {
    final user = requireUser(userId);
    final viewerId = currentUserId;
    return user.copyWith(
      isFollowedByMe: viewerId != null && isFollowing(viewerId, userId),
      ventures: [
        for (final record in ventures)
          if (record.ownerId == userId)
            VentureSummary(id: record.id, name: record.name, type: record.type),
      ],
    );
  }

  VentureRecord requireVenture(String ventureId) {
    for (final record in ventures) {
      if (record.id == ventureId) {
        return record;
      }
    }
    throw const NotFoundFailure('That venture no longer exists.');
  }

  /// The venture in [record] with its owner's current details.
  Venture ventureFor(VentureRecord record) {
    return Venture(
      id: record.id,
      owner: requireUser(record.ownerId).toSummary(),
      name: record.name,
      type: record.type,
      category: record.category,
      description: record.description,
      createdAt: record.createdAt,
      mission: record.mission,
      location: record.location,
      website: record.website,
      email: record.email,
      phone: record.phone,
      yearEstablished: record.yearEstablished,
      socialLinks: record.socialLinks,
    );
  }

  /// Stores a venture for [ownerId] from an already validated [draft], and
  /// tells listeners about it and about the owner's changed profile.
  VentureRecord addVenture(String ownerId, VentureDraft draft) {
    _createdVentures += 1;
    String? optional(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final website = optional(draft.website);
    final record = VentureRecord(
      id: 'v_new_$_createdVentures',
      ownerId: ownerId,
      name: draft.name.trim(),
      type: draft.type!,
      category: draft.category!,
      description: draft.description.trim(),
      createdAt: clock(),
      mission: draft.mission.trim(),
      location: draft.location.trim(),
      website: website == null ? null : Validators.normalizeLink(website),
      email: optional(draft.email),
      phone: optional(draft.phone),
      yearEstablished: int.tryParse(draft.yearEstablished.trim()),
      socialLinks: List.unmodifiable([
        for (final link in draft.socialLinks) Validators.normalizeLink(link)!,
      ]),
    );
    ventures.add(record);
    _ventureUpdates.add(ventureFor(record));
    _profileUpdates.add(profileFor(ownerId));
    return record;
  }

  /// Stores [user] and tells listeners that the profile changed.
  void saveUser(UserProfile user) {
    users[user.id] = user.copyWith(isFollowedByMe: false);
    _profileUpdates.add(profileFor(user.id));
  }

  /// A new account. [firstName] and [lastName] stand in for the name Google
  /// gives the real backend.
  UserProfile createUser({
    required String email,
    required University university,
    String firstName = '',
    String lastName = '',
  }) {
    _createdUsers += 1;
    final user = UserProfile(
      id: 'u_new_$_createdUsers',
      email: email,
      username: uniqueUsername(usernameFromEmail(email)),
      firstName: firstName,
      lastName: lastName,
      universityId: university.id,
      location: university.defaultLocation,
      joinedAt: clock(),
    );
    users[user.id] = user;
    return user;
  }

  /// [base] if nobody has it, otherwise [base] with the lowest free number
  /// appended ("a.student.2").
  String uniqueUsername(String base) {
    var candidate = base;
    var number = 1;
    while (isUsernameTaken(candidate)) {
      number += 1;
      candidate = usernameWithNumber(base, number);
    }
    return candidate;
  }

  /// The post in [record] as the signed-in user sees it.
  Post postFor(PostRecord record) {
    final viewerId = currentUserId;
    final intent = mockIntents
        .where((intent) => intent.id == record.intentId)
        .firstOrNull;
    final eventId = record.eventId;
    final event = eventId == null
        ? null
        : events.events.where((e) => e.id == eventId).firstOrNull;
    return Post(
      id: record.id,
      author: requireUser(record.authorId).toSummary(),
      text: record.text,
      createdAt: record.createdAt,
      intent: intent,
      photo: record.hasPhoto
          ? PostPhoto(
              url: '',
              thumbUrl: '',
              width: 4,
              height: 3,
              alt: record.photoAlt,
            )
          : null,
      event: event == null
          ? null
          : PostEvent(
              id: event.id,
              title: event.title,
              startsAt: event.startTime,
              place: event.location,
              goingCount: event.attendeeIds.length,
              going: viewerId != null && event.attendeeIds.contains(viewerId),
            ),
      likeCount: record.baseLikeCount + record.likedBy.length,
      liked: viewerId != null && record.likedBy.contains(viewerId),
      mine: record.authorId == viewerId,
      status: record.status,
      commentCount: comments
          .where((c) => c.postId == record.id && !c.removed)
          .length,
      commentsOff: record.commentsOff,
    );
  }

  void notifyPostChanged(PostRecord record) {
    _postUpdates.add(postFor(record));
  }

  Future<void> dispose() async {
    await _profileUpdates.close();
    await _postUpdates.close();
    await _ventureUpdates.close();
    await chat.dispose();
    await clubs.dispose();
    await events.dispose();
  }

  // ---------------------------------------------------------------------------
  // Seed data
  // ---------------------------------------------------------------------------

  void _seed() {
    final now = clock();
    const alu = Universities.alu;

    UserProfile student({
      required String id,
      required String username,
      required String firstName,
      required String lastName,
      required String bio,
      required String programme,
      required int followers,
      required int followingCount,
      required DateTime joinedAt,
      List<String> links = const [],
      List<String> interests = const [],
      List<String> skills = const [],
      String? intake,
      String? countryCode,
      int usernameChanges = 0,
      DateTime? lastUsernameChangeAt,
    }) {
      return UserProfile(
        id: id,
        email: '$username@${alu.emailDomains.first}',
        universityId: alu.id,
        joinedAt: joinedAt,
        username: username,
        firstName: firstName,
        lastName: lastName,
        bio: bio,
        programme: programme,
        location: alu.defaultLocation,
        intake: intake,
        year: _yearOfStudy(intake),
        countryCode: countryCode,
        links: links,
        interests: interests,
        skills: skills,
        followersCount: followers,
        followingCount: followingCount,
        usernameChangeCount: usernameChanges,
        lastUsernameChangeAt: lastUsernameChangeAt,
        onboardingComplete: true,
      );
    }

    final seeded = [
      student(
        id: demoUserId,
        username: 'hita_poppa',
        firstName: 'Hita',
        lastName: 'Poppa',
        bio:
            'Software engineering student at ALU. Building small things, '
            'breaking them, and writing down what I learn.',
        programme: alu.programmes.first,
        followers: 500,
        followingCount: 2600,
        joinedAt: DateTime(2026, 1, 12),
        links: const [
          'https://example.com/hita',
          'https://example.com/hita/portfolio',
        ],
        interests: const ['Coding', 'Startups', 'Design'],
        skills: const ['Coding', 'Design', 'Collaboration'],
        intake: '2026-01',
        countryCode: 'NG',
        usernameChanges: 1,
        lastUsernameChangeAt: DateTime(2026, 1, 20),
      ),
      student(
        id: 'u_kenny',
        username: 'kenny_larry',
        firstName: 'Kenny',
        lastName: 'Larry',
        bio: 'Debate club regular. Ask me about public speaking.',
        programme: alu.programmes[2],
        followers: 132,
        followingCount: 210,
        joinedAt: DateTime(2026, 1, 15),
        interests: const ['Debate', 'Football', 'Poetry'],
        skills: const ['Collaboration'],
        intake: '2025-09',
        countryCode: 'KE',
      ),
      student(
        id: 'u_shola',
        username: 'sholahomes',
        firstName: 'Shola',
        lastName: 'Homes',
        bio: 'Designer in training. Sketches first, pixels later.',
        programme: alu.programmes[1],
        followers: 87,
        followingCount: 143,
        joinedAt: DateTime(2026, 2, 3),
        interests: const ['Design', 'Photography', 'Fashion'],
        skills: const ['Design', 'User Research'],
        intake: '2025-09',
        countryCode: 'NG',
      ),
      student(
        id: 'u_kennys',
        username: 'kennyshomes',
        firstName: 'Kenny',
        lastName: 'Shomes',
        bio: 'Backend, coffee, and long walks around campus.',
        programme: alu.programmes.first,
        followers: 240,
        followingCount: 98,
        joinedAt: DateTime(2026, 1, 28),
        interests: const ['Coding', 'Fintech', 'Gaming'],
        skills: const ['Coding', 'Debugging', 'Deploying'],
        intake: '2025-05',
        countryCode: 'RW',
      ),
      student(
        id: 'u_maria',
        username: 'maria_hope',
        firstName: 'Maria',
        lastName: 'Hope',
        bio: 'Entrepreneurial leadership student. Community first.',
        programme: alu.programmes.last,
        followers: 64,
        followingCount: 71,
        joinedAt: DateTime(2026, 2, 17),
        interests: const ['Volunteering', 'Debate', 'Film'],
        skills: const ['Documentation', 'Feedback Analysis'],
        intake: '2026-01',
        countryCode: 'GH',
      ),
      // Sends Hita a message request (spec F10.2).
      student(
        id: 'u_amara',
        username: 'amara_obi',
        firstName: 'Amara',
        lastName: 'Obi',
        bio: 'Photographer. Always looking for golden hour.',
        programme: alu.programmes[1],
        followers: 41,
        followingCount: 60,
        joinedAt: DateTime(2026, 3, 2),
        interests: const ['Photography', 'Film', 'Travel'],
        intake: '2025-09',
      ),
    ];
    for (final user in seeded) {
      users[user.id] = user.id == demoUserId
          ? user.copyWith(role: UserRole.fromApi(AppConfig.mockRole))
          : user;
    }

    following[demoUserId] = {'u_kenny'};

    posts.addAll([
      PostRecord(
        id: 'p_1',
        authorId: demoUserId,
        text:
            'Week one of the capstone sprint is done. Team formed, idea '
            'validated, repo created. #kickstart',
        createdAt: now.subtract(const Duration(hours: 3)),
        intentId: 'win',
        hasPhoto: true,
        baseLikeCount: 142,
        likedBy: {'u_kenny', 'u_shola', 'u_maria'},
      ),
      PostRecord(
        id: 'p_2',
        authorId: demoUserId,
        text:
            'Two people to practise mock interviews with this weekend. Any '
            'takers? #careers #peerlearning',
        createdAt: now.subtract(const Duration(days: 2, hours: 5)),
        intentId: 'looking_for',
        baseLikeCount: 31,
        likedBy: {'u_kennys'},
      ),
      PostRecord(
        id: 'p_3',
        authorId: 'u_kenny',
        text:
            'Hackathon kickoff is on. Bring a laptop and an idea. Who else '
            'is coming? #hackathon',
        createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        intentId: 'going_to',
        eventId: 'e_hackathon',
        baseLikeCount: 58,
        likedBy: {demoUserId, 'u_maria'},
      ),
      PostRecord(
        id: 'p_4',
        authorId: 'u_shola',
        text:
            'Redesigned the club poster three times today. Version one was '
            'the best. #design',
        createdAt: now.subtract(const Duration(days: 4)),
        hasPhoto: true,
        baseLikeCount: 76,
        likedBy: {demoUserId},
      ),
      PostRecord(
        id: 'p_5',
        authorId: 'u_kennys',
        text: 'Finally fixed the bug. It was a missing await.',
        createdAt: now.subtract(const Duration(days: 6)),
        intentId: 'win',
        baseLikeCount: 19,
      ),
      PostRecord(
        id: 'p_6',
        authorId: 'u_maria',
        text:
            'Where do you print posters near campus? Need 20 by Friday for '
            'the workshop.',
        createdAt: now.subtract(const Duration(hours: 1)),
        intentId: 'asking',
        baseLikeCount: 4,
      ),
    ]);

    comments.addAll([
      CommentRecord(
        id: 'cm_1',
        postId: 'p_2',
        authorId: 'u_kenny',
        text: "I'm in. Saturday morning works for me.",
        createdAt: now.subtract(const Duration(days: 2, hours: 3)),
      ),
      CommentRecord(
        id: 'cm_2',
        postId: 'p_2',
        authorId: 'u_maria',
        text: 'Count me in too, I have a product interview next week.',
        createdAt: now.subtract(const Duration(days: 2, hours: 1)),
      ),
      CommentRecord(
        id: 'cm_3',
        postId: 'p_3',
        authorId: 'u_shola',
        text: 'See you there!',
        createdAt: now.subtract(const Duration(hours: 20)),
      ),
    ]);

    ventures.addAll([
      VentureRecord(
        id: 'v_buildlog',
        ownerId: demoUserId,
        name: 'BuildLog',
        type: VentureType.venture,
        category: 'Technology',
        description:
            'A study journal for software engineering students: log what you '
            'built each day and share your progress with your cohort.',
        mission: 'Help student builders learn in public.',
        location: alu.defaultLocation,
        website: 'https://example.com/buildlog',
        yearEstablished: 2026,
        createdAt: now.subtract(const Duration(days: 20)),
      ),
      VentureRecord(
        id: 'v_girls_lead',
        ownerId: 'u_maria',
        name: 'Girls Who Lead Africa',
        type: VentureType.ngo,
        category: 'Education',
        description:
            'Weekend leadership workshops for secondary-school girls, run by '
            'university student volunteers.',
        mission: 'Every girl leaves school ready to lead.',
        location: 'Accra, Ghana',
        email: 'hello@example.com',
        yearEstablished: 2024,
        socialLinks: const ['https://example.com/girlswholead'],
        createdAt: now.subtract(const Duration(days: 9)),
      ),
      VentureRecord(
        id: 'v_shola_studio',
        ownerId: 'u_shola',
        name: 'Shola Studio',
        type: VentureType.business,
        category: 'Creative & Media',
        description:
            'Posters, logos and social media kits for student clubs and '
            'small businesses around campus.',
        location: alu.defaultLocation,
        phone: '+250 788 000 000',
        yearEstablished: 2025,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      VentureRecord(
        id: 'v_campus_ride',
        ownerId: 'u_kennys',
        name: 'CampusRide',
        type: VentureType.venture,
        category: 'Transport & Logistics',
        description:
            'Shared rides between campus and the city, booked by WhatsApp '
            'and split fairly between riders.',
        location: alu.defaultLocation,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ]);

    // One of each kind the demo account can get (spec F15).
    notifications[demoUserId] = [
      AppNotification(
        id: 'n_1',
        type: NotificationType.like,
        payload: const {
          'postId': 'p_2',
          'count': 5,
          'likers': [
            {'id': 'u_kenny', 'firstName': 'Kenny'},
            {'id': 'u_shola', 'firstName': 'Shola'},
          ],
        },
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
      AppNotification(
        id: 'n_2',
        type: NotificationType.newFollower,
        payload: const {'userId': 'u_shola', 'firstName': 'Shola'},
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      AppNotification(
        id: 'n_3',
        type: NotificationType.introAccepted,
        payload: const {
          'conversationId': 'c_kenny',
          'userId': 'u_kenny',
          'firstName': 'Kenny',
        },
        createdAt: now.subtract(const Duration(days: 1)),
        isRead: true,
      ),
      AppNotification(
        id: 'n_4',
        type: NotificationType.feedbackStatus,
        payload: const {
          'feedbackId': 'f_1',
          'status': 'planned',
          'message': "Thanks to you, we're building this.",
        },
        createdAt: now.subtract(const Duration(days: 3)),
        isRead: true,
      ),
      AppNotification(
        id: 'n_5',
        type: NotificationType.newFollower,
        payload: const {'userId': 'u_maria', 'firstName': 'Maria'},
        createdAt: now.subtract(const Duration(days: 9)),
        isRead: true,
      ),
      AppNotification(
        id: 'n_6',
        type: NotificationType.postResult,
        payload: const {'postId': 'p_2', 'result': 'approved'},
        createdAt: now.subtract(const Duration(days: 12)),
        isRead: true,
      ),
      AppNotification(
        id: 'n_7',
        type: NotificationType.newFollower,
        payload: const {'userId': 'u_kennys', 'firstName': 'Kenny'},
        createdAt: now.subtract(const Duration(days: 20)),
        isRead: true,
      ),
    ];

    recentSearches[demoUserId] = ['u_maria'];
  }
}

/// The seeded students' year of study, counted from their intake to
/// November 2026 so the demo data (and the goldens) never drift. The API
/// stores the real value.
int? _yearOfStudy(String? intake) {
  final start = Intake.tryParse(intake);
  if (start == null) return null;
  const now = (year: 2026, month: 11);
  final months = (now.year - start.year) * 12 + now.month - start.month;
  return months < 0 ? null : months ~/ 12 + 1;
}
