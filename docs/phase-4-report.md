# Phase 4 report: Posting

Branch `phase-4-posting` in both repos, PR into `staging` in each. Stacked
on Phases 0–3, which aren't merged yet: merge those first, in order.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Share is idempotent | **Met.** Server: `posting.db-spec.ts` ("sharing to 3 people makes 3 messages, and a retry makes none"). App: `mock_post_repository_test.dart` (same AC against the mock), `share_cubit_test.dart` (one key per sheet, reused on Send again), `live_post_repository_test.dart` (the key goes to the server). |
| Replies go to chat | **Met.** Server: `posting.db-spec.ts` ("a reply goes to a private chat with the post quoted, never a thread"). App: `chat_thread_cubit_test.dart` ("the first message carries the quoted post, once"), `home_screen_test.dart` ("Reply opens a private chat with the post quoted"). There is no comment route. |

## Acceptance criteria and their tests

| Spec | Criterion | Test |
|---|---|---|
| F3 | Liking updates instantly and reconciles with the server | `post_list_cubit_test.dart` (instant, then server; rollback offline; double tap), `home_screen_test.dart`, `live_post_repository_test.dart`, `posting.db-spec.ts` (idempotent) |
| F3 | A hidden post disappears with an Undo toast | `post_list_cubit_test.dart` (divider moves too), `home_screen_test.dart`, `posting.db-spec.ts`, `mock_post_repository_test.dart` |
| F3 | Never shows posts from users I blocked or who blocked me | `posting.db-spec.ts`, `mock_post_repository_test.dart` |
| F3 | Your people first, "caught up" divider, then More | `posting.db-spec.ts` (order, caughtUpIndex, paging across both with no repeats), `feed_cubit_test.dart`, `home_screen_test.dart` |
| F3 | 3 skeletons, empty state, Offline strip | `home_screen_test.dart` |
| F4 | Intent tags from the server; lead line and placeholder change | `create_post_cubit_test.dart`, `create_screen_test.dart`, `live_post_repository_test.dart` |
| F4 | 300 characters, counter from 250 | `posting.db-spec.ts`, `create_post_cubit_test.dart`, `create_screen_test.dart` |
| F4 | One photo at ≤1600 px, q80; GPS stripped | `create_screen_test.dart` (picker asked for 1600/80); the server re-encodes every upload without metadata (Phase 1, `media` tests) |
| F4 | A held post never appears in any feed | `posting.db-spec.ts`, `mock_post_repository_test.dart`, `post_card_test.dart` (held banner) |
| F4/F17 | Going to / Event posts make an event; others tap Going; it feeds Find → Events | `posting.db-spec.ts`, `mock_post_repository_test.dart` (shows in Find), `post_list_cubit_test.dart`, `post_card_test.dart` |
| F5 | Sharing to 3 people creates 3 messages and no duplicates on retry | as above |
| F5 | A DM to someone new goes as a request | `posting.db-spec.ts`, `mock_post_repository_test.dart` |
| F5 | "Sent to Maria and 2 others" | `share_cubit_test.dart`, `home_screen_test.dart` |
| F8 | Likes tab not returned for other users | `posting.db-spec.ts`, `mock_post_repository_test.dart` |
| F12 | Restricted students can't post | `posting.db-spec.ts` |

Test counts: backend 118 unit + 81 database tests; app 631 tests.

## What was built

**Backend** (`src/posts`)
- Feed with one cursor across "your people" and "More", the caught-up
  index, and every exclusion (blocks both ways, mutes, hides, suspended
  and deleted authors, held and removed posts).
- Create with intents, one photo (public scope, must be your own ready
  upload), and an event for Going to / Event posts.
- Likes, hide / unhide, delete, profile tabs (posts, media, likes).
- Share into chats and to people (DMs or requests as needed), idempotent
  per target, with per-target failures.
- Event view and RSVP.

**App**
- Home: "The Network" header, Meet today, posts, "You're caught up with
  your people", "More from <your university>", skeletons, empty state,
  Offline strip, paging, pull to refresh.
- PostCard: tilted 42 avatar, name, @handle · time, intent badge,
  hashtags, 4:3 photo (tap for full screen), event block with Going and a
  count, Like with the pop, Reply, Send, ••• (Hide with Undo, Block,
  Copy link; Delete on your own), held banner.
- Create: full-screen sheet, Cancel, "To everyone at <university>", intent
  chips, lead line and placeholder, counter from 250, photo, event fields,
  "Replies come to your chat, not a public thread."
- Send sheet: post preview, search, recent chats with tilted avatars and a
  check badge, note, "Send to N", Copy link and More (OS share sheet),
  "Sent to … and N others" with Open chats.
- Reply: the DM opens with the post quoted above the composer.
- Profile tabs: Posts, Media, Likes (yours only).
- Mock and live `PostRepository`; the mock follows the server's rules and
  its event posts appear in Find → Events.

## Not done in this phase, and why

- **Pre-post check, nudge card, held flow from the composer, Report**:
  Phase 5 (the server already stores and hides held posts).
- **"Help me write"**: Compass, Phase 6.
- **Single-app share tiles** (WhatsApp, Instagram, …): need the list of
  apps to query declared in `ios/Runner/Info.plist` and the Android
  manifest (platform folders; your approval).
- **Public `/p/<id>` page with Open Graph**: lives on the web domain, which
  isn't chosen yet.
- **Feed on disk for cold-start offline**: needs a local database package
  (your approval).
- **Hashtag taps**: the spec doesn't say where they go.
