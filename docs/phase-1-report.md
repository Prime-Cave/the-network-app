# Phase 1 report: Identity

Branch `phase-1-identity` in both repos, PR into `staging` in each. Both
are stacked on the Phase 0 PRs, which aren't merged yet: merge Phase 0
first.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Profile completeness drives the checklist | **Met.** The server computes the five items (`GET /me/profile-completeness`); the app shows "Help people know it's you" with "N of 5" on your own profile until all five are done, then never again. Tests: `identity.db-spec.ts` (server), `identity_test.dart` and `identity_screens_test.dart` (app). |
| Palette switch updates the whole app live | **Met.** Settings → Appearance has the four palettes as preview tiles; tapping one restyles every screen at once and saves it to your account, so it follows you to a new phone. Test: `identity_screens_test.dart`. |

## Acceptance criteria and their tests

| Spec | Criterion | Test |
|---|---|---|
| F2 | Can't continue with fewer than 3 interests | `onboarding_cubit_test.dart` ("can't continue with fewer than 3"); server `identity.db-spec.ts` |
| F2 | Tray updates within 300 ms of a tap | `onboarding_cubit_test.dart` (150 ms debounce, then one call) |
| F2 | Tray shows only students who allow discovery, never blocked ones | `identity.db-spec.ts` ("onboarding tray") |
| F8 | Likes tab isn't shown for other people | `identity_screens_test.dart` |
| F8 | Profile colour limited to the 12 person colours | `identity.db-spec.ts` |
| F8.1 | Shared context is true | `context.spec.ts`, `identity.db-spec.ts` |
| F8.3 | Checklist ticks itself and hides for good | `identity.db-spec.ts`, `identity_test.dart` |
| F10.4 | One country group; switching asks first (409) | `identity.db-spec.ts`, plus a database index that refuses a second one |
| F10.6 | Intake group joined automatically, can't be left | `identity.db-spec.ts` |
| F1/F16 | Username changes once every 30 days; old names held 30 days and still find you | `identity.db-spec.ts`, `username-rules.spec.ts` |
| F13 | After a block neither profile opens; follows end both ways | `identity.db-spec.ts`, `identity_test.dart`, `identity_screens_test.dart` |
| F18 | Venture fields and limits | `identity_test.dart`, `users.dto` validation |
| §9 | Photos stripped of metadata, WebP at two sizes | `image-processing.spec.ts` |

Test counts: backend 83 unit + 17 database tests; app 483 tests.

## What was built

**Backend** (`the-network-api`)
- The spec's whole data model (§6), so later phases only add code.
- `/me`: profile, interests, onboarding, username, avatar, venture,
  checklist, username availability.
- `/users/:idOrUsername` with the shared context and relationship.
- Follow, block, mute. Groups: intake (automatic), country (one only),
  clubs and custom groups, with their group chats.
- Catalog: `/interests`, `/intents`, `/countries`.
- Media: one-time upload links, server-side WebP re-encoding with
  metadata stripped, private bucket for chat photos.
- The auth guard loads the student: deleted accounts get 401, suspended
  ones 403 with when and why.
- Tests against a real database (`network_test`), with a guard that refuses
  to wipe any database whose name lacks "test".

**App** (`The-Network`)
- Live repositories for profiles, settings and photo uploads, through
  `AuthorizedApi` (adds the token, refreshes it once when it expires).
- Onboarding: the spec's 16 interests, 3 minimum ("Pick 2 more"), a live
  tray of students who share them, then the intake group and the chosen
  country's group.
- Profiles: checklist card, venture card, shared-context card, interest
  chips, streak count on your own profile, Likes tab only on yours, Block
  from ••• (with confirmation).
- Venture editor and interests editor; photo change from the checklist.
- Settings: Appearance (palette tiles, System/Light/Dark), Privacy (show me
  in People and Find, chat streaks, who can message me), Blocked accounts.

## Not done in this phase, and why

- **Taking a photo with the camera**: needs a camera permission line in
  `ios/Runner/Info.plist`, a platform folder I was told to ask about. Picking
  from the library works without it.
- **Report and Share profile** in the ••• menu arrive with Phase 5 (safety)
  and Phase 4 (sharing).
- **Profile colour and banner pickers** in Edit profile: the server and the
  banner already use the chosen colour; the picker UI is still to build.
- The checklist's "Join your intake and clubs" row opens the old Network
  screen until groups move to Chat in Phase 3.
- Chat photos need the private bucket (see blockers).

## How to try it

1. Start the backend (`docs/SETUP.md` in the-network-api); the new
   migrations apply with `prisma migrate deploy`.
2. `flutter run --dart-define=BACKEND=live` and sign in.
3. Onboarding: pick fewer than 3 interests and the button says how many
   more; the tray fills as you tap.
4. Open your profile: the checklist shows what's missing. Add a photo,
   a venture, interests; each row ticks itself.
5. Settings → Appearance: tap Ocean; the whole app changes.
