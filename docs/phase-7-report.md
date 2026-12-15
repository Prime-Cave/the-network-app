# Phase 7 report: Pilot hardening

Branch `phase-7-pilot` in both repos, PR into `staging` in each. Stacked
on Phases 0–6, which aren't merged yet: merge those first, in order.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Section 9 met | **Partly.** Met and tested: rate limits, no PII in analytics or push text, accessibility at 200% text and icon labels, reduced motion (already in `AppMotion`), crash reporting (Sentry, PII off). Not met here: cold-start and scroll timings need a real mid-range Android; the Data saver toggle needs a connectivity package; offline queueing of posts and likes needs a local database package; TalkBack/VoiceOver need a person. See below. |
| Pilot checklist signed off | **Yours.** The blockers list is the checklist. |

## Acceptance criteria and their tests

| Spec | Criterion | Test |
|---|---|---|
| F15 | New follower, once per follower | `notifications.db-spec.ts` |
| F15 | Likes batched: "Kenny and 4 others liked your post" | `notifications.db-spec.ts`, `push.spec.ts`, `notification_presentation_test.dart`, `notifications_screen_test.dart` |
| F15 | Message request notifies; push text never has message contents | `notifications.db-spec.ts`, `push.spec.ts` |
| F15 | Message: push only, respecting chat mute and user mute | `notifications.db-spec.ts` |
| F15 | Mention in a group | `notifications.db-spec.ts` |
| F15 | Intro accepted (they replied), once | `notifications.db-spec.ts` |
| F15 | Post approved/removed, report resolved, feedback Planned/Shipped | `safety.db-spec.ts` (from Phase 5), `notification_presentation_test.dart` |
| F15 | Event you're going to starts in 2 hours; held post's event doesn't | `notifications.db-spec.ts`, `push.spec.ts` |
| F15 | Never streak reminders, "you haven't posted", follower counts | No such type exists; `push.spec.ts` lists every type's text |
| F15 | `/notifications` with unread dot on the bell | `notifications_screen_test.dart`, `phase7_test.dart` |
| F15 | Quiet hours 22:00–07:00 Kigali, silent not dropped | `notifications.db-spec.ts` |
| F15 | Settings per type | `notifications.db-spec.ts`, `phase7_test.dart`, `notifications_screen_test.dart`, `live_settings_repository_test.dart` |
| §7 | Event reminders, SLA alert, hourly request expiry | `notifications.db-spec.ts` |
| §8 | `POST /analytics/events`, batched every 30s and on background | `phase7_test.dart` |
| §8 | Key events tracked; no message contents, ever | `notifications.db-spec.ts` ("keeps known events and only their allowed props"; "the server records first messages… No row holds message text"), `phase7_test.dart` |
| §9 | Text scaling to 200% | `accessibility_test.dart` (9 screens) |
| §9 | Labels on every icon button | `accessibility_test.dart` |

Test counts: backend 182 unit + 149 database tests; app 769 tests.

## What was built

**Backend**
- `GET /notifications`, `GET /notifications/unread`, mark one or all read;
  `PUT`/`DELETE /devices` for push tokens.
- Triggers for every F15 type in follows, likes, messages (requests,
  replies to a hi, mentions, push-only messages) and an event reminder job.
- `PushSender` interface with a logging stand-in until FCM; quiet hours;
  invalid tokens removed.
- `POST /analytics/events` with an allow-list; server-side
  `first_message_sent`, `first_message_replied`, `streak_started`,
  `group_created`.
- Jobs: moderation SLA alert, event reminders, hourly request expiry,
  90-day notification purge.

**App**
- `/notifications` rebuilt for the F15 types, each tappable to what it's
  about; the bell on Home shows an unread dot.
- Settings → Notifications: a switch per type and quiet hours.
- `Analytics` batches events every 30 seconds and on background; key
  events tracked in People, Find, QR, Chat, Share and Notifications.
- Live `NotificationRepository` (it was on the mock).
- Layout fixes found by the 200% text test.

## Not done in this phase, and why

- **Push on phones**: needs a Firebase project, `google-services.json`, the
  APNs key and the `firebase_messaging` package (your OK). The server side
  is done; see the blockers list.
- **Store builds**: need signing keys, store accounts and the bundle
  identifier decision, which are yours.
- **Performance timings** (cold start < 2.5s, 60fps): need a real
  mid-range Android and a profile build.
- **Data saver** and **offline queueing**: need `connectivity_plus` and a
  local database package (your OK).
- **Screen readers**: the automated checks pass; TalkBack and VoiceOver
  need a person on real devices.
- **Changing quiet-hours times in the app**: the server accepts them; the
  app shows them read-only.
