# Phase 5 report: Safety and feedback

Branch `phase-5-safety` in both repos, PR into `staging` in each. Stacked
on Phases 0–4, which aren't merged yet: merge those first, in order.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Typing "you're so stupid" and tapping Post shows the nudge | **Met.** App: `create_screen_test.dart` ("\"you're so stupid\" shows the nudge instead of posting"), `create_post_nudge_test.dart` (device check; the server's check when the phone missed it or is offline). Server: `safety.db-spec.ts` (422 `nudge`, nothing stored). |
| A held post never reaches a feed until approved | **Met.** `safety.db-spec.ts`, `create_post_nudge_test.dart`, `moderation_test.dart` (approve publishes it). |
| Bullying reports are reviewed first | **Met.** `safety.db-spec.ts` (queue order), `moderation-rules.spec.ts`, `moderation_test.dart`. |

## Acceptance criteria and their tests

| Spec | Criterion | Test |
|---|---|---|
| F4 | Pre-post check on the phone and again on the server | `word_list_test.dart`, `wordlist.spec.ts`, `create_post_nudge_test.dart`, `safety.db-spec.ts` |
| F4 | Nudge: Edit post / Send for review; outcomes logged without text | `create_post_nudge_test.dart`, `create_screen_test.dart`, `live_safety_repository_test.dart`, `safety.db-spec.ts` |
| F4 | Send for review holds the post; "Held for review. We'll let you know." | `create_screen_test.dart`, `create_post_nudge_test.dart`, `safety.db-spec.ts` |
| F13.1 | Report from a post, a profile, a message, a group | `post_card_test.dart` (menu), `report_cubit_test.dart`, `mock_safety_repository_test.dart`, `safety.db-spec.ts` (every target type) |
| F13.1 | Bullying asks who it's aimed at; Block and Hide on by default | `safety_sheets_test.dart`, `report_cubit_test.dart` |
| F13.1 | The post is hidden from the reporter at once | `mock_safety_repository_test.dart`, `safety.db-spec.ts` |
| F13.1 | Confirmation copy; self-harm shows who to contact | `safety_sheets_test.dart` |
| F13.1 | Contact Student Support opens Feedback with Report chosen | `safety_sheets_test.dart` |
| F13.1 | 20 reports a day; no duplicate open reports | `safety.db-spec.ts` |
| F13.2 | Strike policy: bullying warn → restrict 7 d → suspend; threats suspend and escalate | `moderation-rules.spec.ts`, `safety.db-spec.ts`, `moderation_test.dart` |
| F13.3 | Queue by priority, then count, then age; students get 404 | `safety.db-spec.ts`, `auth.guard.spec.ts`, `moderation_test.dart` |
| F13.3 | Opening starts the review clock; SLA dashboard | `safety.db-spec.ts`, `moderation_test.dart` |
| F13.3 | Reporters hear "resolved", never the outcome | `safety.db-spec.ts` |
| F13.3 | Suspension revokes sessions; expiry lifts it | `safety.db-spec.ts`, `auth.guard.spec.ts` |
| F14 | Feedback 3–1000 characters, five types, 10 a day | `feedback_test.dart`, `feedback-rules.spec.ts`, `safety.db-spec.ts` |
| F14 | Screenshot and app context attached by default, private; off sends none | `feedback_test.dart`, `safety_sheets_test.dart`, `safety.db-spec.ts` |
| F14 | "Your feedback" list with status pills | `feedback_test.dart`, `safety_sheets_test.dart` |
| F14 | Report feedback for Student Support only; counts for the rest | `moderation_test.dart`, `safety.db-spec.ts` |
| F14 | Planned and Shipped tell the student once | `safety.db-spec.ts`, `moderation_test.dart` |

Test counts: backend 138 unit + 107 database tests; app 711 tests.

## What was built

**Backend** (`src/moderation`, `src/feedback`, `src/notifications`)
- Word list (en, fr, rw, sw) with the shared normaliser, behind a
  `TextClassifier` interface; the post route checks it and holds posts
  sent for review.
- Reports with target checks, the daily limit, de-duplication, hide /
  block / mute for the reporter, and moderator alerts for self-harm.
- Moderator queue, detail, actions with the strike policy, audit rows,
  session revoking on suspend, automatic lifting, and the SLA stats.
- Feedback with private screenshots, the inbox with role-based Report
  visibility, status notices and a CSV export with formula cells defused.
- `GET /me` returns the role; the auth guard enforces suspensions and
  lifts expired ones.

**App**
- Create: the nudge card (Edit post, Send for review), checked on the
  phone first and again by the server; abandon is logged.
- Report sheet: reasons with the urgent ones first, the bullying step
  (aimed at, Block, Hide their posts), details for Something else, the
  confirmation with what happens next, self-harm contacts, and Contact
  Student Support.
- Report from the post menu, a profile's ••• menu, a chat's header and a
  message's long-press.
- Feedback sheet from Home and Settings → Help: Pilot label, type chips,
  Report notice, attach switch, "Your feedback" with status pills.
- Moderation (moderators and admins only): queue with open and closed,
  report detail with actions, durations and confirmation, the feedback
  inbox with status changes, and review times.
- Mock and live repositories for safety, feedback and moderation; the mock
  follows the server's rules (`MOCK_ROLE` picks the demo role).

## Not done in this phase, and why

- **Phone model in feedback**: needs `device_info_plus` (your approval).
- **App version from the store build**: needs `package_info_plus`; comes
  from build settings until then.
- **Campus security number**: not in the spec; build setting until given.
- **Word list review** by native speakers of French, Kinyarwanda and
  Swahili.
- **Push for moderator alerts and notices**: Phase 7 (they're stored as
  notifications now).
- **Compass output reports**: the target type is accepted; the Report
  button arrives with Compass in Phase 6.
