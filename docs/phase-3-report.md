# Phase 3 report: Talking

Branch `phase-3-talking` in both repos, PR into `staging` in each. Stacked
on Phases 0, 1 and 2, which aren't merged yet: merge those first, in order.

## Exit criteria (spec §10)

| Criterion | State |
|---|---|
| Placement-rule tests pass | **Met.** Server: `chat-rules.spec.ts` (every combination of archived, favourite, group, mention). App: `mock_chat_repository_test.dart` and `chat_list_cubit_test.dart` (tabs), `live_chat_repository_test.dart` (rows from the API land in the right tab). |
| Streak unit tests pass | **Met.** `streak-rules.spec.ts` covers start, counting, pause after one missed week, end after two, and the system message; `talking.db-spec.ts` runs them against the database; the mock follows the same rules (`mock_chat_repository_test.dart`). |
| Offline send works | **Met.** A send that fails for want of a connection stays as "Not sent", and the next poll sends it again with the same client id; the server stores a client id once. Tests: `chat_thread_cubit_test.dart` ("a message sent offline goes on reconnect, exactly once"), `talking.db-spec.ts` (idempotent clientId). |

## Acceptance criteria and their tests

| Spec | Criterion | Test |
|---|---|---|
| F10 | Favouriting a group moves it from Groups to Favourites and back on Undo | `chat_list_cubit_test.dart`, `chat_screens_test.dart` (toast Undo) |
| F10 | Archiving a favourite moves it to Archived | `chat_list_cubit_test.dart`, `mock_chat_repository_test.dart`, `talking.db-spec.ts` |
| F10 | A student cannot be in two country groups (409) | `identity.db-spec.ts` (Phase 1) |
| F10 | Sending offline queues and sends on reconnect without duplicates | as above |
| F10.1 | An archived chat stays archived when messages arrive, except on an @mention | `mock_chat_repository_test.dart`, `talking.db-spec.ts` |
| F10.1 | No dot on Archived | `chat_list_cubit_test.dart`, `talking.db-spec.ts` (unread summary) |
| F10.2 | A first message to someone who doesn't follow you is a request; one message until accepted | `talking.db-spec.ts`, `mock_chat_repository_test.dart`, `chat_thread_cubit_test.dart`, `chat_screens_test.dart` |
| F10.2 | Accept / Delete | same files, plus `requests_screen` cases in `chat_screens_test.dart` |
| F10.2 | Requests expire after 30 days | `talking.db-spec.ts` |
| F10.3 | First-conversation context card | `chat_thread_cubit_test.dart`, `chat_screens_test.dart` |
| F10.3 | Message types text, photo, post share, system | `live_chat_repository_test.dart`, `mock_chat_repository_test.dart`, `chat_thread_cubit_test.dart` |
| F10.3 | Typing indicator | `talking.db-spec.ts`, `chat_thread_cubit_test.dart`, `chat_screens_test.dart` |
| F10.4 | Group owners and moderators can delete any message | `talking.db-spec.ts` |
| F10.5 | Name 3–40, unique among open groups; open → club, closed → custom | `mock_chat_repository_test.dart`, `live_chat_repository_test.dart`, `chat_screens_test.dart` |
| F11 | A week counts when both message; pause then end | `streak-rules.spec.ts`, `talking.db-spec.ts` |
| F11 | Hidden when either student turns streaks off | `talking.db-spec.ts`, `mock_chat_repository_test.dart` |
| — | Strangers can't read a conversation; blocks close the DM | `talking.db-spec.ts`, `mock_chat_repository_test.dart` |

Test counts: backend 114 unit + 58 database tests; app 585 tests.

## What was built

**Backend**
- Conversations: four tabs from one placement rule, favourite / archive /
  mute, unread and mention state, keyset cursors, the unread summary, one
  conversation for the header.
- Messages: text, photo (private bucket), post share, system; client-id
  idempotency; mentions; delete (own, or any for group owners and
  moderators); read; typing.
- Message requests: created on a first message, one message until
  accepted, accept by reply or button, delete, 30-day expiry job.
- Streaks: weekly counting in Kigali time, the system message, the Monday
  job that pauses and ends them, hidden when either student turns them off.
- Realtime: a socket.io gateway at `/realtime` that checks the token on
  connect and sends each student their own events.

**App**
- Chat: segmented Favourites · Chats · Archived · Groups (opens on
  Favourites), unread dots, rows with tilted avatar, preview, streak chip,
  mention badge and unread dot; ••• and long-press actions, swipe left to
  archive, a toast with Undo for every move; Message requests row and the
  "How streaks work" explainer in Chats; Create a group and Class /
  Country / Clubs sections in Groups.
- Message requests screen: sender, shared context (all of it for intros),
  the message, Accept / Delete.
- Conversation: header with ••• (View profile, Mute, Block), "Request
  sent" subtitle, first-conversation card, system messages, photo and
  shared-post bubbles, "Message deleted", typing line, composer with photo
  button, Accept / Delete instead of the composer for a request to you, and
  "Request sent" after your one message.
- New group: name with a live initial tile, "Anyone at ALU can find and
  join" (university name from the list), people search, "<name> is live".
- Find: Join on an open group in the Clubs tab.
- Mock and live `ChatRepository`; the mock follows the server's rules.

## Not done in this phase, and why

- **Realtime in the app**: needs a socket.io client package (your
  approval). The app polls every 10 s, the spec's fallback.
- **Messages on disk for offline reading**: needs a local database package
  (your approval). Open chats keep their messages in memory; failed sends
  retry when the connection is back.
- **Compass openers and the Compass header button**: Phase 6.
- **Report** on requests and in the chat menu: Phase 5.
- **Group admin screens** (rename, photo, roles, remove members): the
  server routes exist (Phase 1) and owners and moderators can already
  delete messages in the chat; the settings screens aren't built yet.
