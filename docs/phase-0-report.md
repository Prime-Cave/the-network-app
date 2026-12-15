# Phase 0 report: Foundations

Branch `phase-0-foundations` in both repos, PR into `staging` in each.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Golden tests for core widgets in light and dark | **Met.** 18 goldens: violet light, violet dark, citrus light (`test/goldens/`). Run with `flutter test --tags golden`. |
| Sign-in works with a real @alustudent.com account | **Met** (12 Nov): you signed in with your ALU account in live mode and reached onboarding. Follow-up from that test: onboarding now uses your Google name and photo instead of asking, and back works on every step. |
| …and refuses others | **Met on the server.** A gmail.com account gets 403 with the spec's message (tested end to end against the local database earlier today, and in unit tests). The app shows the server's message. |

### To try it again (5 minutes)

1. Start the backend (`docs/SETUP.md` in the-network-api).
2. In the app repo, run:
   ```bash
   flutter run --dart-define=BACKEND=live
   ```
3. Tap **Sign in with Google** and use `a.student@alustudent.com` (the
   consent screen's test user). You should land on onboarding as
   `a.student`.
4. Close and reopen the app: you should stay signed in.
5. Sign out, then try a personal Gmail account. It can't get past Google
   while the consent screen is in Testing; once it's published, the server
   refuses it with "The Network is for ALU students…".

## What was built

**Backend**
- Sign-in with Google ID tokens: `POST /auth/google`, `POST /auth/refresh`,
  `POST /auth/sign-out`. ALU domain checked on the server. 15-minute access
  tokens; 30-day refresh tokens stored hashed and rotated; reusing an old
  one ends the whole session family.
- Usernames from the email per F1 (`a.student`, clashes `.2`, `.3`).
- Rate limiting: 300 requests a minute per student (per IP before sign-in),
  then 429. (Correction: the first version of this report claimed it, but
  the package was only installed; it was switched on later on 12 November.)
- Sentry from `SENTRY_DSN` with personal data off. `GET /profile/me` now returns `isOnboarded`.

**App**
- Design tokens generated from `design/tokens.json` (+ the spec-only values
  in `tokens.additions.json`); 4 palettes × light/dark = 8 themes; bundled
  Bricolage Grotesque and Inter.
- Core widgets (§3.7): AppButton, TiltedAvatar, choice chips, Tag,
  StreakChip, SegmentedTabs, SwitchRow, FloatingNavBar, AppSheet, AppToast,
  EmptyState; PressScale and EnterAnimation with reduced-motion support.
  PostCard and IntroCard come with their features (Phases 2 and 4).
- Floating nav with Home, People, Create, Chat, You; routes moved to the
  spec's paths; the app opens on Home.
- `AppConfig.backend` mock | live. Live sign-in uses Google, keeps the
  session in secure storage, restores it on launch and signs out on the
  server too.
- App ID `com.primecave.dnetwork`; app name "The Network".

## Tests

- App: 439 tests pass; `flutter analyze` clean.
- Backend: all auth tests pass (38 across auth and profile). Six old
  scaffold specs fail on `staging` too (they can't load the `file-type`
  module or their providers); three are fixed by the access-gaps PR, the
  rest when those modules are rebuilt.

## Changes you should know about

- **Platform folders** (approved with the Google setup): iOS Info.plist has
  the Google client ID and URL scheme; Android release builds now have the
  INTERNET permission (only debug builds did before), and debug builds may
  use plain http to reach the local API.
- **Removed:** the old bottom nav and its test, replaced by the floating nav
  and `test/widgets/app_shell_test.dart`, which keeps its "each tab has its
  own icon" regression check.
- **Tests changed to follow the spec, not weakened:** usernames drop bad
  characters instead of replacing them with `_`, clashes become `name.2`, the
  limit is 30, the wrong-domain message is the spec's, and signed-in users
  land on Home instead of Chat.

## Known gaps, carried forward

- In live mode only sign-in is real. Onboarding, profiles, feed and chat
  still use the mock store, so onboarding is asked again on each launch
  until Phase 1 saves it to the API.
- Opening the app offline in live mode goes to sign-in (the session is
  kept, not lost). Proper offline start comes with Phase 3/7.
- Existing screens still look like the old design apart from colours and
  fonts; each is restyled in its feature's phase.
- People and Create are placeholders until Phases 2 and 4.
