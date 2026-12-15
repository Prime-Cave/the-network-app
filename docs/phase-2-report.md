# Phase 2 report: Meeting people

Branch `phase-2-meeting-people` in both repos, PR into `staging` in each.
Stacked on Phase 0 and Phase 1, which aren't merged yet: merge those first,
in order.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Intro reasons are true | **Met.** The reason is the strongest context the server finds in data both students have (same event RSVP in the last 14 days, open club, intake, country group, interests). Tests: `meeting-people.db-spec.ts` checks every reason against the context service; `mock_people_repository_test.dart` does the same for the mock. |
| Event lists respect the attendee-only rule | **Met.** `GET /places/e:<id>/people` answers 403 to anyone who didn't RSVP, and to everyone 14 days after the event. Tests: `meeting-people.db-spec.ts`, `mock_people_repository_test.dart`, `live_people_repository_test.dart`. |

## Acceptance criteria and their tests

| Spec | Criterion | Test |
|---|---|---|
| F6 | A blocked person never appears (even after the day's three were made) | `meeting-people.db-spec.ts`, `mock_people_repository_test.dart` |
| F6 | Skipped people don't return for 30 days | `meeting-people.db-spec.ts` (day 9 gone, day 33 back), `mock_people_repository_test.dart` |
| F6 | The reason shown is true | as above |
| F6 | Excludes discovery off, suspended, mutual follows, existing chats | `meeting-people.db-spec.ts` |
| F6 | Not all three from one context | `intro-rules.spec.ts` |
| F7 | A non-attendee gets 403 for an event's people | `meeting-people.db-spec.ts`, `mock_people_repository_test.dart` |
| F7 | Group lists show only discovery-on students, never blocked ones | `meeting-people.db-spec.ts`, `mock_people_repository_test.dart` |
| F7 | Search: 2 characters, 250 ms debounce | `find-rules.spec.ts`, `people_cubits_test.dart`, `people_screens_test.dart` |
| F7 | Search within 500 ms p95 | Prefix queries on indexed columns, 20 rows; to measure on the pilot data set in Phase 7. |
| F9 | Expired code says "This code has expired. Ask them to refresh it." | `meeting-people.db-spec.ts`, `live_people_repository_test.dart`, `people_screens_test.dart` |
| F9 | The QR screen never shows another student's email | `meeting-people.db-spec.ts`, `mock_people_repository_test.dart`, `people_screens_test.dart` |
| F9 | Blocked students can't add each other (403) | `meeting-people.db-spec.ts`, `mock_people_repository_test.dart` |

Test counts: backend 100 unit + 35 database tests; app 519 tests.

## What was built

**Backend**
- Intros: the 06:00 Kigali job, made-on-demand for late joiners, the
  diversity rule, read-time filtering, skip, say hi (opens the DM).
- `ConversationsService.openDm`, honouring "Who can message me".
- Find: search, places in four categories, people lists with the privacy
  rules, cursor pages.
- QR: rotating 10-minute tokens, resolve, hourly clean-up.

**App**
- People: today's three as a swipeable deck with two ghost cards behind,
  "1 of 3", reason with a pin, one-line bio, "You both like" tags, Not today
  / Say hi buttons (and swipes), the after-three message and the day's log.
- Home: Meet today card; Later folds it into "Maria stays in People until
  tonight. See all three".
- Find: search as you type, Intakes · Clubs · Country · Events tabs, place
  chips with your own first, the note line, a 3-column face grid with paging.
- QR: the profile's QR button, Show my code (rotating code, white card
  tilted -2°), Scan their code (camera explained first, corner marks and a
  scan line, result sheet with Follow and Say hi), and `/add/<token>` for
  links opened from outside the app.
- Mock and live `PeopleRepository`; the mock follows the server's rules.

## Not done in this phase, and why

- **iOS scanning**: needs `NSCameraUsageDescription` in Info.plist (platform
  folder; your OK). Hidden on iOS until then; see the blockers list.
- **Opening the app from a scanned link** (`thenetwork://add/...`): the app
  route exists; iOS and Android must register the `thenetwork` scheme in
  their platform folders (your OK).
- **Screen brightness** and **Open Settings** buttons need new packages.
- **"Ask Compass"** link arrives with Compass (Phase 6).

## How to try it

1. Backend: no new migration. Start it as in `docs/SETUP.md`.
2. App, mock: `flutter run`. Open People for today's three; Home shows
   Meet today; the search bar opens Find; on your profile, the QR button.
3. App, live: `flutter run --dart-define=BACKEND=live`.
