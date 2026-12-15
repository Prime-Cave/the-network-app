# The Network

> **Retired.** The Network is no longer developed or deployed. It has been
> succeeded by **Familiar**, a ground-up native rewrite (Swift/SwiftUI and
> Kotlin/Compose with a new server). This repository is kept as a portfolio
> showcase. No live backend, keys or user data are attached to it.

A social app that helps university students who keep seeing each other around
campus actually meet, by name. Built for African Leadership University (ALU)
in Kigali, with sign-in limited to students' school Google accounts. The last
phase of this codebase renamed the app to "Familiar", which is why the
screenshots below carry that name.

Its companion backend (NestJS, Prisma, Postgres) is kept private.

| Sign in | Home | People | This week | Chat (dark) | My code |
|---|---|---|---|---|---|
| ![Sign-in](docs/phase-10-screens/sign_in_violet_light.png) | ![Home](docs/phase-10-screens/home_violet_light.png) | ![People](docs/phase-10-screens/people_violet_light.png) | ![This week](docs/phase-10-screens/week_violet_light.png) | ![Chat](docs/phase-10-screens/chat_favourites_violet_dark.png) | ![QR code](docs/phase-10-screens/qr_my_code_violet_dark.png) |

All people, posts and messages in the screenshots are made-up sample data
from the in-app mock backend. More renders, in several themes and at 200%
text size, are in [`docs/phase-9-screens/`](docs/phase-9-screens) and
[`docs/phase-8-screens/`](docs/phase-8-screens).

## What it did

Built in eleven phases (0 to 10), each with written exit criteria and a
report in [`docs/`](docs):

| Phase | What shipped |
|---|---|
| 0. Foundations | Design tokens generated from JSON, golden tests for core widgets, real Google sign-in restricted to `@alustudent.com` and checked by the server |
| 1. Identity | Profiles, profile-completeness checklist, four live-switchable colour palettes, light and dark mode |
| 2. Meeting people | A "People" deck whose intro reasons are always true (same event, club, intake or country), search, and QR codes to add someone in person |
| 3. Talking | Direct messages, country and club groups, favourites, archive, mute, @mentions, weekly streaks, offline sending that never duplicates a message |
| 4. Posting | Feed, likes, idempotent sharing, replies that go to a private chat instead of a public thread |
| 5. Safety | A kindness nudge before posting hurtful text, held posts, reports and a moderation queue that reviews bullying first |
| 6. Compass | An in-app assistant that answers questions about campus life and never reveals private chats, closed groups or hidden students |
| 7. Pilot hardening | Rate limits, no personal data in analytics or push text, 200% text and screen-reader support, reduced motion, privacy-safe crash reporting |
| 8–9. Design fidelity | Profile and chat redesign, a full design-audit pass, contrast checks as unit tests |
| 10. Rebrand | Refocused the product on one goal (two students who have seen each other around, talking by name) and renamed it Familiar |

## Stack

- **Flutter / Dart**, one codebase for Android and iOS
- **State:** `flutter_bloc` (Cubits only), **navigation:** `go_router`
- **Architecture:** feature-first, with `domain` / `data` / `presentation`
  layers per feature; screens only ever see repository interfaces
- **Two backends behind the same interfaces:** an in-memory mock (the
  default, runs fully offline) and the live NestJS API
- **Auth:** Google ID tokens verified by the server, tokens in the platform
  keychain (`flutter_secure_storage`)
- **Quality:** about 850 unit, widget and golden tests; golden renders in
  several themes and text sizes; `flutter analyze` clean
- **Observability:** Sentry with personal data off (now disabled by default)

## Running it

The default mock mode needs nothing else:

```sh
flutter pub get
flutter test
flutter run
```

"Sign in with Google" opens a stand-in account chooser. Pick the demo account
to land in a populated app, or type any `@alustudent.com` address to go
through onboarding as a new student.

Live mode needs your own copy of the backend and your own Google OAuth
clients. Nothing real ships with this repository:

```sh
flutter run --dart-define=BACKEND=live \
  --dart-define=API_BASE_URL=http://localhost:8000 \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<your web client id> \
  --dart-define=GOOGLE_IOS_CLIENT_ID=<your ios client id>
```

For iOS, also replace `YOUR_IOS_CLIENT_ID` in `ios/Runner/Info.plist`.

## Code tour

```
lib/
  app/        composition root: dependencies, router and its redirect rules, tab shell
  core/       config, mock backend and seed data, network client, theme tokens, shared widgets
  features/   auth, onboarding, profile, people, search, chat, posts, feed, media,
              events, clubs, ventures, compass, safety, moderation, feedback,
              notifications, settings
test/         unit, cubit, widget and golden tests, mirroring lib/
docs/         phase reports, decisions, design and rebrand notes
tool/         design-token generator and screenshot harness
```

Good places to start reading:

- `lib/app/router/redirect.dart`: one function decides where a user may be
  (splash, sign-in, onboarding or the app); screens never navigate on auth.
- `lib/core/data/mock_backend.dart`: the in-memory "server" that makes the
  whole app work offline and in tests.
- `docs/decisions.md` and `docs/phase-10-copy-deck.md`: why the product
  changed shape.

## Credits

- Rebuild, backend integration and phases 0–10: Tomisin Akinfemiwa
  ([@Prime-Cave](https://github.com/Prime-Cave)).
- Fonts: Inter and Bricolage Grotesque, under the SIL Open Font License
  (`assets/fonts/OFL-*.txt`).
