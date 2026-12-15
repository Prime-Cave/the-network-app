import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/analytics/analytics_sinks.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/network/api_client.dart';
import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/core/platform/link_sharer.dart';
import 'package:the_network_app/core/platform/screen_capture.dart';
import 'package:the_network_app/features/auth/data/google_id_token_source.dart';
import 'package:the_network_app/features/auth/data/live_auth_repository.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/auth/data/token_store.dart';
import 'package:the_network_app/features/auth/domain/auth_repository.dart';
import 'package:the_network_app/features/chat/data/live_chat_repository.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/clubs/data/mock_club_repository.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';
import 'package:the_network_app/features/compass/data/live_compass_repository.dart';
import 'package:the_network_app/features/compass/data/mock_compass_repository.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';
import 'package:the_network_app/features/events/data/mock_event_repository.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';
import 'package:the_network_app/features/feedback/data/live_feedback_repository.dart';
import 'package:the_network_app/features/feedback/data/mock_feedback_repository.dart';
import 'package:the_network_app/features/feedback/domain/feedback_repository.dart';
import 'package:the_network_app/features/media/data/image_photo_picker.dart';
import 'package:the_network_app/features/media/data/live_media_repository.dart';
import 'package:the_network_app/features/media/data/mock_media_repository.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/moderation/data/live_moderation_repository.dart';
import 'package:the_network_app/features/moderation/data/mock_moderation_repository.dart';
import 'package:the_network_app/features/moderation/domain/moderation_repository.dart';
import 'package:the_network_app/features/notifications/data/live_notification_repository.dart';
import 'package:the_network_app/features/notifications/data/mock_notification_repository.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';
import 'package:the_network_app/features/people/data/live_people_repository.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/posts/data/live_post_repository.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/profile/data/live_profile_repository.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/safety/data/live_safety_repository.dart';
import 'package:the_network_app/features/safety/data/mock_safety_repository.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';
import 'package:the_network_app/features/search/data/mock_search_repository.dart';
import 'package:the_network_app/features/search/domain/search_repository.dart';
import 'package:the_network_app/features/settings/data/live_settings_repository.dart';
import 'package:the_network_app/features/settings/data/mock_settings_repository.dart';
import 'package:the_network_app/features/settings/domain/settings_repository.dart';
import 'package:the_network_app/features/ventures/data/mock_venture_repository.dart';
import 'package:the_network_app/features/ventures/domain/venture_repository.dart';

/// The app's composition root: every repository the UI depends on.
///
/// The UI only ever sees the repository interfaces. `main.dart` picks
/// [AppDependencies.mock] or [AppDependencies.live] by `AppConfig.backend`.
class AppDependencies {
  AppDependencies({
    required this.authRepository,
    required this.profileRepository,
    required this.postRepository,
    required this.notificationRepository,
    required this.searchRepository,
    required this.settingsRepository,
    required this.ventureRepository,
    required this.chatRepository,
    required this.clubRepository,
    required this.eventRepository,
    required this.mediaRepository,
    required this.photoPicker,
    required this.peopleRepository,
    required this.safetyRepository,
    required this.compassRepository,
    required this.feedbackRepository,
    required this.moderationRepository,
    this.linkSharer = const SystemLinkSharer(),
    BoundaryScreenCapture? screenCapture,
    Analytics? analytics,
  }) : screenCapture = screenCapture ?? BoundaryScreenCapture(),
       analytics = analytics ?? Analytics(MemoryAnalyticsSink());

  /// Everything backed by one shared in-memory [MockBackend].
  ///
  /// [pickGoogleAccount] stands in for Google's account chooser. Without it,
  /// signing in always opens the seeded demo account.
  factory AppDependencies.mock({
    MockBackend? backend,
    GoogleAccountPicker? pickGoogleAccount,
    PhotoPicker? photoPicker,
    LinkSharer? linkSharer,
  }) {
    final store = backend ?? MockBackend();
    return AppDependencies(
      authRepository: MockAuthRepository(store, pickAccount: pickGoogleAccount),
      profileRepository: MockProfileRepository(store),
      postRepository: MockPostRepository(store),
      notificationRepository: MockNotificationRepository(store),
      searchRepository: MockSearchRepository(store),
      settingsRepository: MockSettingsRepository(store),
      ventureRepository: MockVentureRepository(store),
      chatRepository: MockChatRepository(store),
      clubRepository: MockClubRepository(store),
      eventRepository: MockEventRepository(store),
      mediaRepository: MockMediaRepository(store),
      photoPicker: photoPicker ?? ImagePhotoPicker(),
      peopleRepository: MockPeopleRepository(store),
      safetyRepository: MockSafetyRepository(store),
      compassRepository: MockCompassRepository(store),
      feedbackRepository: MockFeedbackRepository(store),
      moderationRepository: MockModerationRepository(store),
      linkSharer: linkSharer ?? const SystemLinkSharer(),
      analytics: Analytics(store.analyticsSink),
    );
  }

  /// Sign-in, profiles and settings against the API; everything else still
  /// on [MockBackend] until each feature's live repository lands in its
  /// phase.
  ///
  /// The signed-in student is copied into the mock store so the mock
  /// repositories treat them as the current user.
  factory AppDependencies.live({
    ApiClient? api,
    TokenStore? tokens,
    GoogleIdTokenSource? google,
    MockBackend? backend,
  }) {
    final store = backend ?? MockBackend();
    final domains = Universities.all.expand((u) => u.emailDomains).toList();
    final client =
        api ??
        ApiClient(
          baseUrl: Uri.parse(AppConfig.apiBaseUrl),
          transport: dartIoTransport(),
        );
    final tokenStore = tokens ?? SecureTokenStore();
    final authorized = AuthorizedApi(api: client, tokens: tokenStore);
    final live = LiveAuthRepository(
      api: client,
      tokens: tokenStore,
      google:
          google ??
          PluginGoogleIdTokenSource(
            serverClientId: AppConfig.googleServerClientId,
            clientId: AppConfig.googleIosClientId,
            // A hint for the chooser only when there is one school.
            hostedDomain: domains.length == 1 ? domains.single : null,
          ),
    );
    final mock = AppDependencies.mock(backend: store);
    final media = LiveMediaRepository(authorized);
    return AppDependencies(
      authRepository: _LiveUserOnMockData(live, store),
      profileRepository: LiveProfileRepository(authorized),
      postRepository: LivePostRepository(authorized),
      notificationRepository: LiveNotificationRepository(authorized),
      searchRepository: mock.searchRepository,
      settingsRepository: LiveSettingsRepository(authorized),
      ventureRepository: mock.ventureRepository,
      chatRepository: LiveChatRepository(
        authorized,
        // The signed-in student, copied into the store at sign-in.
        currentUserId: () => store.currentUserId ?? '',
      ),
      clubRepository: mock.clubRepository,
      eventRepository: mock.eventRepository,
      mediaRepository: media,
      photoPicker: mock.photoPicker,
      peopleRepository: LivePeopleRepository(authorized),
      safetyRepository: LiveSafetyRepository(authorized),
      compassRepository: LiveCompassRepository(authorized),
      feedbackRepository: LiveFeedbackRepository(authorized, media),
      moderationRepository: LiveModerationRepository(authorized),
      analytics: Analytics(LiveAnalyticsSink(authorized)),
    );
  }

  /// Pilot analytics, batched (spec §8).
  final Analytics analytics;
  final AuthRepository authRepository;
  final ProfileRepository profileRepository;
  final PostRepository postRepository;
  final NotificationRepository notificationRepository;
  final SearchRepository searchRepository;
  final SettingsRepository settingsRepository;
  final VentureRepository ventureRepository;
  final ChatRepository chatRepository;
  final ClubRepository clubRepository;
  final EventRepository eventRepository;
  final MediaRepository mediaRepository;
  final PhotoPicker photoPicker;
  final LinkSharer linkSharer;
  final PeopleRepository peopleRepository;
  final SafetyRepository safetyRepository;
  final CompassRepository compassRepository;
  final FeedbackRepository feedbackRepository;
  final ModerationRepository moderationRepository;

  /// Wraps the app so feedback can attach a screenshot (spec F14).
  final BoundaryScreenCapture screenCapture;
}

/// Signs in with the live API, then makes that student the mock store's
/// current user, so the features still on mock data (posts, chat, clubs,
/// events) have someone to act as. Goes once those are live.
class _LiveUserOnMockData implements AuthRepository {
  _LiveUserOnMockData(this._live, this._store);

  final AuthRepository _live;
  final MockBackend _store;

  UserProfile _adopt(UserProfile user) {
    if (!_store.users.containsKey(user.id)) {
      _store.saveUser(user);
    }
    _store.currentUserId = user.id;
    return _store.profileFor(user.id);
  }

  @override
  Future<UserProfile?> restoreSession() async {
    final user = await _live.restoreSession();
    return user == null ? null : _adopt(user);
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    return _adopt(await _live.signInWithGoogle());
  }

  @override
  Future<void> signOut() async {
    await _live.signOut();
    _store.currentUserId = null;
  }
}
