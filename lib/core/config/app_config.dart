/// Which backend the app talks to (spec 4.1).
enum BackendMode {
  /// The in-memory `MockBackend`: runs offline, for UI work and tests.
  mock,

  /// The NestJS API at [AppConfig.apiBaseUrl].
  live,
}

/// Product rules that are easy to tune in one place.
abstract final class AppConfig {
  /// Set at build time: `--dart-define=BACKEND=live`. Mock by default.
  static const BackendMode backend = String.fromEnvironment('BACKEND') == 'live'
      ? BackendMode.live
      : BackendMode.mock;

  /// The API's address: `--dart-define=API_BASE_URL=...`. The default is the
  /// local Docker backend; an Android emulator reaches it at 10.0.2.2.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  /// Google OAuth client IDs (not secrets). The Web client is the audience
  /// the server checks ID tokens against; iOS needs its own client too.
  /// Only live mode uses them. This is a retired showcase, so no real IDs
  /// ship with it: pass your own with `--dart-define` to try live mode.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );

  /// Where crash reports go (Sentry). Off unless a DSN is passed with
  /// `--dart-define=SENTRY_DSN=...`; the original project has been retired.
  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// iOS kills an app that opens the camera without
  /// `NSCameraUsageDescription` in Info.plist. Flip this once that key is
  /// added (see docs/phase-2-report.md); until then iOS hides QR scanning.
  /// Android declares the camera permission through mobile_scanner.
  static const bool iosCameraUsageDeclared = false;

  static const int usernameMinLength = 3;
  static const int usernameMaxLength = 30;
  static const int nameMaxLength = 40;
  static const int bioMaxLength = 160;
  static const int maxProfileLinks = 3;
  static const int maxRecentSearches = 10;
  static const int notificationsPageSize = 5;

  /// Posts in one page of the Home feed (spec F3), as the server sends them.
  static const int feedPageSize = 20;

  /// The longest post (spec F4), and where the composer's counter appears.
  static const int postMaxLength = 300;
  static const int postCounterFrom = 250;

  /// Where a post's public link points (spec F5: `https://[domain]/p/<id>`).
  /// The domain is not chosen yet (see docs/decisions.md).
  static const String shareLinkBase = String.fromEnvironment(
    'SHARE_LINK_BASE',
    defaultValue: 'https://thenetwork.example',
  );

  /// The app's version and build for feedback context (spec F14). Set with
  /// `--dart-define=APP_VERSION=1.0.0 --dart-define=APP_BUILD=12` until a
  /// package-info package is approved.
  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: 'dev',
  );
  static const String appBuild = String.fromEnvironment('APP_BUILD');

  /// Campus security's number for the Report feedback notice (spec F14).
  /// Empty until the university gives it; the notice then leaves it out.
  static const String campusSecurityPhone = String.fromEnvironment(
    'CAMPUS_SECURITY_PHONE',
  );

  /// The mock demo account's role. `--dart-define=MOCK_ROLE=moderator`
  /// shows the moderation screens without a server.
  static const String mockRole = String.fromEnvironment(
    'MOCK_ROLE',
    defaultValue: 'student',
  );

  static const int ventureNameMaxLength = 60;
  static const int ventureDescriptionMaxLength = 500;
  static const int ventureMissionMaxLength = 200;
  static const int maxVentureSocialLinks = 5;
  static const int chatMessageMaxLength = 2000;

  /// Messages in one page of a chat, as the server sends them.
  static const int chatPageSize = 50;

  /// How often an open chat list or thread asks for news while there's no
  /// socket (spec F10: "poll every 10 s" fallback).
  static const Duration chatPollInterval = Duration(seconds: 10);

  static const int clubNameMaxLength = 50;
  static const int clubDescriptionMaxLength = 500;
  static const int announcementTitleMaxLength = 80;
  static const int announcementMaxLength = 1000;

  static const int eventTitleMaxLength = 80;
  static const int eventDescriptionMaxLength = 1000;
  static const int eventLocationMaxLength = 100;
  static const int eventMaxCapacity = 10000;
  static const int eventCommentMaxLength = 500;

  /// How long an event without an end time is treated as running.
  static const Duration eventDefaultLength = Duration(hours: 2);

  /// Post media keeps its own shape within these bounds, as on Instagram:
  /// no taller than 4:5 portrait and no wider than 1.91:1 landscape.
  static const double mediaMinAspectRatio = 4 / 5;
  static const double mediaMaxAspectRatio = 1.91;

  /// Delay between the last keystroke and a lookup (username check, search).
  static const Duration inputDebounce = Duration(milliseconds: 400);
}
