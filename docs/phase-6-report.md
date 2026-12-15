# Phase 6 report: Compass

Branch `phase-6-compass` in both repos, PR into `staging` in each. Stacked
on Phases 0–5, which aren't merged yet: merge those first, in order.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Privacy test passes (no private chat leakage) | **Met.** Server: `compass.db-spec.ts` ("never returns content from a private chat, private group or hidden student": a private message, a closed group and a discovery-off bio all carry a unique word; no reply or opener contains it). App: `compass_test.dart` (the same check against the mock). |
| Refusals work | **Met.** Server: `compass-rules.spec.ts` (crisis, looks, location, harassment, sexual, and look-alikes that must pass), `compass.db-spec.ts` (each refusal end to end; crisis alerts a moderator without the text). App: `compass_test.dart`, `compass_screen_test.dart`. |

## Acceptance criteria and their tests

| Spec | Criterion | Test |
|---|---|---|
| F12 | Compass can't return content from a private chat | as above |
| F12 | Openers never auto-send | `compass.db-spec.ts` (no message or conversation created), `compass_test.dart`, `chat_screens_test.dart` ("Compass openers fill the composer and never send") |
| F12 | Find people: 2–5 cards with a true why and Say hi | `compass.db-spec.ts`, `compass_test.dart`, `compass_screen_test.dart` (Say hi opens the chat; nothing sent) |
| F12 | Never blocked students or discovery off | `compass.db-spec.ts`, `compass_test.dart` |
| F12 | What's on: this week's events, not held or blocked | `compass.db-spec.ts`, `compass-rules.spec.ts` (Kigali ranges) |
| F12 | Draft a post → Edit and post | `compass.db-spec.ts` (nothing posted), `compass_screen_test.dart` (opens Create with the draft) |
| F12 | Help me write: Compass's version, used only on Use this | `compass.db-spec.ts`, `compass_test.dart`, `create_screen_test.dart` |
| F12 | The pre-post check runs on Compass drafts | `compass.db-spec.ts`, `compass_test.dart` |
| F12 | Crisis language: care, contacts, a human check | `compass.db-spec.ts`, `compass_test.dart`, `compass_screen_test.dart` |
| F12 | 30 a day | `compass.db-spec.ts`, `compass_test.dart` |
| F12 | Stored 30 days, purged; delete sooner | `compass.db-spec.ts`, `compass_test.dart`, `compass_screen_test.dart` |
| F12 | Use Compass off hides it (server 403) | `compass.db-spec.ts`, `compass_test.dart`, `live_settings_repository_test.dart` |
| F12 | Footer always visible; tagline in the header | `compass_screen_test.dart` |
| F10.1 | Quiet Compass button in the Chat header | `chat_screens_test.dart` |
| F10.3 | Openers only before your first message; hidden once you type | `chat_screens_test.dart` |

Test counts: backend 175 unit + 128 database tests; app 741 tests.

## What was built

**Backend** (`src/compass`)
- `POST /compass/messages`, `GET /compass/openers/:userId`, `GET` and
  `DELETE /compass/history`, `GET /compass`.
- `CompassTools`: the only way to data, with the privacy rules inside.
- `CompassModel` interface with a rule-based model until the LLM provider
  is chosen.
- Guardrails before any model; the pre-post check on everything Compass
  writes; moderator alert on crisis language.
- 30 a day, 30-day retention, daily purge, Use Compass enforced.

**App**
- `/compass`: header with the tagline, starters, my questions and
  Compass's replies as native cards (people with Say hi, events, drafts
  with Edit and post, support contacts), footer always visible, long-press
  to report a reply, Delete Compass history.
- Entry points: Chat header button, Help me write in Create, Ask Compass on
  Find's empty search, openers in a first conversation.
- Settings → Compass: Use Compass, Delete Compass history.
- Mock and live `CompassRepository`; the mock follows the server's rules.

## Not done in this phase, and why

- **A real LLM**: the provider and model are for the team to choose (spec
  §9). The rule-based model handles the pilot's five capabilities; a
  provider adapter replaces it in one place. See the blockers list.
- **Streaming replies**: the rule-based model answers at once; streaming
  comes with an LLM.
- **Crisis contact details**: placeholders until given.
- **Event cards open nothing**: there's no single-event screen since events
  moved onto posts.
