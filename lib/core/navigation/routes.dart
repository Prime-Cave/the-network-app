/// Every route path in the app, in one place so screens never hard-code a
/// location string.
abstract final class Routes {
  static const String splash = '/splash';
  static const String signIn = '/sign-in';
  static const String onboarding = '/onboarding';

  // The floating nav's tabs (spec 4.2). Create is not a tab: it opens
  // [create] as a full-screen modal.
  static const String home = '/home';
  static const String people = '/people';
  static const String chat = '/chat';

  /// Chat with the Groups tab open (the profile checklist's "join your
  /// intake and clubs").
  static const String chatGroups = '/chat?tab=groups';
  static const String me = '/me';

  /// Find someone you've seen around (spec F7).
  static const String peopleFind = '/people/find';

  /// "Where are you going this week?" Once after onboarding (with
  /// [peopleWeekFirst]), and from People when there are no intros.
  static const String peopleWeek = '/people/week';
  static const String peopleWeekFirst = '/people/week?first=1';
  static const String create = '/create';

  /// Create with an intent already chosen, such as `event` (spec F17).
  static String createWith(String intentId) =>
      '$create?intent=${Uri.encodeQueryComponent(intentId)}';

  /// The retired Network screen (Ventures, Clubs, Events). It has no entry
  /// point any more and goes once ventures, groups and events land in their
  /// new places (Phases 1, 3 and 4).

  // Full-screen routes pushed above the tabs
  static const String editProfile = '/edit-profile';
  static const String settings = '/settings';
  static const String blockedAccounts = '/settings/blocked';

  /// The moderation queue, feedback inbox and review times (spec F13.3,
  /// F14). Moderators and admins only.
  static const String compass = '/compass';
  static const String moderation = '/moderation';
  static const String moderationReportPattern = '/moderation/reports/:reportId';

  static String moderationReport(String reportId) =>
      '/moderation/reports/$reportId';

  /// Add or edit your venture (spec F18).
  static const String editVenture = '/me/venture';

  /// Change your interests (spec F2).
  static const String editInterests = '/me/interests';
  static const String notifications = '/notifications';

  /// Show my code (spec F9).
  static const String myCode = '/me/code';

  /// Scan their code (spec F9).
  static const String scanCode = '/me/code/scan';

  /// A scanned `thenetwork://add/<token>` link opened from outside the app.
  static const String addByCodePattern = '/add/:token';

  static String addByCode(String token) => '/add/$token';
  static const String userPattern = '/users/:userId';
  static const String userInfoPattern = '/user-info/:userId';
  static const String addVenture = '/ventures/new';
  static const String venturePattern = '/ventures/:ventureId';
  static const String conversationPattern = '/conversations/:conversationId';
  static const String directChatPattern = '/conversations/with/:userId';

  /// Message requests (spec F10.2).
  static const String messageRequests = '/message-requests';

  /// Create a group (spec F10.5).
  static const String newGroup = '/new-group';
  static const String addClub = '/clubs/new';
  static const String clubPattern = '/clubs/:clubId';
  static const String addEvent = '/events/new';
  static const String eventPattern = '/events/:eventId';

  static String user(String userId) => '/users/$userId';

  static String userInfo(String userId) => '/user-info/$userId';

  static String venture(String ventureId) => '/ventures/$ventureId';

  static String club(String clubId) => '/clubs/$clubId';

  static String event(String eventId) => '/events/$eventId';

  static String conversation(String conversationId) =>
      '/conversations/$conversationId';

  /// The direct conversation with [userId], started if there is none yet.
  static String directChat(String userId) => '/conversations/with/$userId';
}
