# Decisions

One line each: date, decision, reason. Newest last.

- 2026-11-12: Docs for the build live in this repo's `docs/`; the backend keeps its own `docs/SETUP.md`. The app repo already held the README and port notes.
- 2026-11-12: Branches: `staging` in both repos; each phase gets `phase-<n>-<name>` off staging, merged into staging by PR; staging goes to `main` when you say so. No direct pushes to main. (Your instruction.)
- 2026-11-12: In this repo, staging starts from `rebuild/mock-backend`, the current app. `main` here is still the old app, 4 commits behind; it catches up at the first staging → main merge.
- 2026-11-12: Programmes are the spec's three (BSE, BEL, IBT), not the backend's five. (Your instruction.)
- 2026-11-12: The old Network tab (Ventures directory, Clubs, Events screens) is retired for the spec's design. Clubs become groups of kind `club`, events feed Find and Compass, ventures move onto profiles. (Your instruction.)
- 2026-11-12: Compass and the moderation classifier run against a stand-in provider behind an interface until you pick one. (Your instruction.)
- 2026-11-12: Event attendee lists are visible to attendees only, counted from the event's end time (start time if there is no end), for 14 days. The host sees the list only if they RSVP'd. The spec names attendees only.
- 2026-11-12: Touch targets are 48 px. The design system's 44 is a minimum; your earlier rule of 48 satisfies both.
- 2026-11-12: Citrus `accent-soft` uses the tokens file (#FFEFE4), not the canvas (#FFE9DA). Tokens are the source the Dart is generated from.
- 2026-11-12: New Flutter packages are pinned exactly; packages already in the app keep their caret ranges until they're next touched (the lockfile pins them anyway).
- 2026-11-12: Backend packages are added with yarn (the repo's lockfile), pinned exactly.
- 2026-11-12: Sign-in moves to Google ID tokens with `google-auth-library`. The People API call and the Web client secret are no longer needed for sign-in.
- 2026-11-12: File storage stays on Supabase's free plan. It costs nothing, and the backend already uses it; Appwrite would mean rewriting the upload flow. Revisit if the 1 GB limit or the 7-day pause gets in the way. (Your choice.)
- 2026-11-12: App ID is `com.primecave.dnetwork` on Android and iOS (also macOS and Linux). It needs no domain; it can't change after the first store release. (Your choice.)
- 2026-11-12: The tokens file lacks the spec's pop/drop curves, pop duration and the -1.5°/2° ghost-card tilts. They live in `design/tokens.additions.json`, merged by the generator, so `design/tokens.json` stays an untouched copy.
- 2026-11-12: Fonts are static Google Fonts files (Bricolage Grotesque 800; Inter 400/500/600/700), bundled with their OFL licences. `google_fonts` is removed.
- 2026-11-12: `AppSpacing` stays as an alias scale (same values as the generated `AppSpace`) so 380 existing uses don't churn. Old radii map to tokens: small → chip 14, medium → input 16, large → card 24.
- 2026-11-12: Existing screens read colours through Material's `ColorScheme`, which is now built from the tokens; new widgets read `context.tokens`. Screens are restyled feature by feature in later phases.
- 2026-11-12: Until profiles store a chosen colour (Phase 1), each student's banner uses one of the 12 person colours picked from their id. The old navy gradient banner is gone (spec: no gradients).
- 2026-11-12: Dark themes' inset top highlight (CSS `inset` shadow) has no Flutter equivalent; it's exposed as `AppColors.raisedHighlight` and drawn as a 1px top border on raised content.
- 2026-11-12: Tabs follow spec 4.2: Home, People, Create (a full-screen modal, not a branch), Chat, You at `/me`. Student search moves to `/people/find` until Find is built (Phase 2). People shows a placeholder until the daily intros (Phase 2), Create until the composer (Phase 4).
- 2026-11-12: The Network screen leaves the nav now but stays at `/network`, unlinked, until ventures, groups and events reach their new homes (Phases 1, 3, 4); then it's deleted.
- 2026-11-12: The floating nav keeps its own strip at the bottom for now instead of floating over content, because existing screens don't pad for it. Each screen moves under it as it's restyled.
- 2026-11-12: `AppConfig.backend` is set with `--dart-define=BACKEND=live`; mock stays the default. Live mode signs in against the API and keeps everything else on the mock store, with the signed-in student copied in as its current user, until each feature's live repository lands.
- 2026-11-12: Live calls use `dart:io`'s `HttpClient` behind a small `ApiClient`, so no HTTP package is added.
- 2026-11-12: Google client IDs live in `AppConfig` as overridable defaults (they aren't secrets). The app asks Google for an ID token addressed to the Web client; the server checks it.
- 2026-11-12: App-side usernames now match the server's (spec F1): bad characters removed, not replaced; max 30; clashes get `.2`, `.3`. The wrong-domain message is the spec's, built from the university list.
- 2026-11-12: Android gets the INTERNET permission in release builds (it only had it in debug), and plain http to the local API in debug builds only. The app's name on both platforms is "The Network".
- 2026-11-12: Performance is a core value (your instruction). Hosting moves to South Africa: measured from Rwanda, Cape Town answers in 94 ms against about 180 ms for Europe. Proposed: Azure for Students, South Africa North; API, Redis and Postgres in one region. Pending your sign-up.
- 2026-11-12: Redis runs on the API's server rather than Redis Cloud: no cost, and no far-away hop on every job.
- 2026-11-12: Firebase is used for push (FCM) only, approved while it stays free. (Your choice.)
- 2026-11-12: Supabase's new secret key (`SUPABASE_SECRET_KEY`) replaces the retiring service_role key; the old setting is read only as a fallback. The publishable key and JWKS URL aren't used: the app never calls Supabase directly, and sign-in is Google, not Supabase Auth.
- 2026-11-12: Name and photo come from Google (spec F1): onboarding shows them and asks for a name only if Google has none. A last name is optional, since some Google accounts lack one.
- 2026-11-12: Back works on every onboarding step; from the first step it returns to sign-in so a student can switch accounts.
- 2026-11-12: Hosting decided: Azure for Students, South Africa North (your choice, after confirming the offer: no card, $100 a year, VM and PostgreSQL B1ms free for 12 months, and the subscription stops rather than charging when credit runs out). The spec's data-region placeholder is South Africa North; uploaded files stay in Supabase (EU) for now.
- 2026-11-12: Hosting changed to Oracle Cloud Free Tier, Johannesburg (your choice). Azure for Students only allows Switzerland, Austria, Spain and India (178 ms at best from Rwanda); Oracle Johannesburg measured 77 ms and its free tier has no end date. API, Redis and Postgres run on one Ampere server with daily off-server backups. Before launch: upgrade to pay-as-you-go (free allowance stays free) with a spending alert.
- 2026-11-12: Sentry: organisation `dnetwork`, data in Sentry's EU region (the organisation's region, set at sign-up). Projects `the-network-api` and `the-network-app`. Traces: all locally, 10% in production. Production stack traces use Node's built-in source maps, so no upload step or auth token.
- 2026-11-12: The app reports crashes with `sentry_flutter` 9.30.1 (your approval), pinned. It's the newest release for Flutter 3.38; 10.x needs Flutter 3.44, so it moves with the next Flutter upgrade. The DSN is an overridable default in `AppConfig` like the Google client IDs (`--dart-define=SENTRY_DSN=` turns reporting off). No personal data; each install gets a random ID. Session Replay is off: it records screens, which would capture students' messages.

## Phase 1 (Identity)

- 2026-11-12: The backend's ALU-Globe modules (announcements, clubs, comments, connections, old posts, reactions, recommendations…) are retired and the spec's data model (§6) is built fresh in one migration. Git keeps the history.
- 2026-11-12: Intakes are made on demand from programme + start month ("BSE · Jan 2025", id `BSE-2025-01`), any month from 2015 to next year, instead of a fixed list nobody gave us. **Pending your confirmation.**
- 2026-11-12: Country groups are named with a demonym for African countries ("Rwandans at ALU") and "From X at ALU" for the rest. **Pending your confirmation.**
- 2026-11-12: The checklist's "Join your intake and clubs" counts as done with an intake plus at least one club. Until groups move to Chat (Phase 3) the row opens the old Network screen. **Pending your confirmation.**
- 2026-11-12: Profile photos are the 400 px WebP thumbnail; the server re-encodes every upload and strips its metadata (location included).
- 2026-11-12: Chat photos go to a second, private Supabase bucket named `private`, opened through links that expire after an hour. Until you create it, sending a chat photo answers "not available yet"; everything else works.
- 2026-11-12: Moderator routes answer 404 to everyone else, so they can't be discovered.
- 2026-11-12: Signing in cancels a pending account deletion (spec: 30-day grace).
- 2026-11-12: The photo picker uses the iOS picker that needs no photo-library permission, so no Info.plist change. Taking a photo with the camera needs one (see the blockers list).
- 2026-11-12: Onboarding keeps its venture steps after the interests step; the spec's "Meet them" button is "Continue" until People exists (Phase 2). Skills are no longer asked for (the spec has none); old profiles keep theirs.
- 2026-11-12: The app's interest list is the spec's 16, kept in the app too so onboarding works offline and with the mock. Profiles store labels; the app sends the server's ids.
- 2026-11-12: Profile links are limited to 3 (spec F16), down from 5.
- 2026-11-12: Choosing a new country in Edit profile is the confirmation the server asks for before moving a student to another country group.
- 2026-11-12: A venture entered during onboarding with the old form is saved as the spec's venture: name, description as the one-liner (cut to 80), stage "Building", website as the link. The venture editor on the profile uses the spec's fields. **Pending your confirmation.**
- 2026-11-12: Profiles open by id inside the app (`/users/:id`); the server also accepts a username, for shared links.
- 2026-11-12: Live data comes through `AuthorizedApi`, which refreshes an expired access token once (shared by calls made at the same moment) and retries; if the refresh fails, the session ends.

## Phase 2 (Meeting people)

- 2026-11-13: The daily intros run as one `@nestjs/schedule` cron at 06:00 Kigali that walks students active in the last 30 days, not a BullMQ fan-out: at pilot size (hundreds of students) it finishes in seconds, and anyone it misses (or who joins after 06:00) gets their three made the first time they open People. Move to BullMQ if the pilot grows past a few thousand.
- 2026-11-13: The diversity rule is "at most two of the three for the same top reason, when there's another reason to use". If everyone shares only one thing, all three can still be about it. **Pending your confirmation.**
- 2026-11-13: People shown in the last 7 days without an answer go behind fresh faces, so the three change from day to day. Said-hi people never come back as intros. **Pending your confirmation.**
- 2026-11-13: Restricted students can still be found and introduced (a restriction limits posting and messaging new people, spec F12); only suspended and deleted accounts are hidden from intros, Find and QR.
- 2026-11-13: Find's search matches the start of a username, full name, first name or last name, and returns 20 at most. Place ids are `g:<groupId>` and `e:<eventId>`; people lists come 30 at a time.
- 2026-11-13: Event places are labelled "Debate night · Thu" with the Kigali weekday. Intake places add " intake" to the group name ("BSE · Jan 2025 intake"), as in the spec's example.
- 2026-11-13: An event's people list is open to attendees from the moment it starts until 14 days later. Before it starts, Find doesn't list it at all (that's the event page's job, Phase 4).
- 2026-11-13: "Say hi" records the hello on the server, then opens the conversation through `/conversations/with/:userId`, which works in both mock and live modes until chat goes live in Phase 3.
- 2026-11-13: QR codes are 32-character random tokens (`thenetwork://add/<token>`), good for 10 minutes; the app swaps in a new one 2 minutes before expiry while the screen is open. `GET /me/qr-token` reuses a code that still has more than 2 minutes left, so opening the screen twice doesn't pile up tokens.
- 2026-11-13: Scanning on iOS is hidden until `NSCameraUsageDescription` is added to `ios/Runner/Info.plist` and `AppConfig.iosCameraUsageDeclared` is set to true (iOS closes any app that opens the camera without that line). Show my code works everywhere. Android's camera permission comes from mobile_scanner's own manifest.
- 2026-11-13: "Raise screen brightness while showing the code" needs a package (`screen_brightness`); not added without your approval. The screen says "Turn up your screen brightness" instead.
- 2026-11-13: "Camera permission denied → button to open Settings" needs a package too (`app_settings` or `permission_handler`); until approved the screen tells the student where to turn it on.
- 2026-11-13: The People header's AI sparkle shows "Coming soon", as the spec asks for the pilot.
- 2026-11-13: The profile's top-left button is now the QR button (spec F8.2); notifications stay on Home's bell.
- 2026-11-13: Find's empty search says "…or ask Compass"; the link to Compass arrives with Compass in Phase 6.
- 2026-11-13: The old student search screen (`features/search`) is no longer routed; Find replaces it. Its code goes in the clean-up after Phase 3, with the Network screen.

## Phase 3 (Talking)

- 2026-11-13: No socket.io client package in the app yet (no new packages without your approval), so the chat list and an open chat ask the server every 10 s (the spec's fallback). The server's socket gateway is built and tested (`/realtime`, JWT on connect, per-student rooms), and `ChatRepository.updates` is where a socket client plugs in.
- 2026-11-13: Restricted students can't send messages (403 `restricted`), not just "can't message new people". Simplest reading of F12. **Pending your confirmation.**
- 2026-11-13: Deleting a request stops the sender from sending another until the receiver follows them or messages them first (403 `request_declined`). **Pending your confirmation.**
- 2026-11-13: After a block, the DM disappears from both students' lists and can't be opened; unblocking brings it back with its history.
- 2026-11-13: "Typing…" is kept in the server's memory for 6 s (one server process in the pilot). With more than one process it moves to Redis.
- 2026-11-13: The chat list is built in memory per request and paged with a keyset cursor (30 a page). Fine for a pilot student's few hundred chats; revisit past that.
- 2026-11-13: Messages are up to 2,000 characters (the spec gives no limit; the server already used 2,000). The app's limit went from 1,000 to match. **Pending your confirmation.**
- 2026-11-13: Archiving a chat clears its @mention, so it stays archived; a later mention brings it back to Chats or Groups.
- 2026-11-13: Muted chats never put a dot on a tab or bold their row.
- 2026-11-13: The chat list's Message requests row shows only when there are requests.
- 2026-11-13: Mute is in the row's ••• menu as well as the chat's header (the spec lists it only in the header).
- 2026-11-13: A request is read in full before answering, and the sender isn't told it was read (no read receipts in the pilot anyway).
- 2026-11-13: Sends that fail for want of a connection are retried by the next poll with the same client id, so they go once the connection is back without a duplicate. Messages are kept in memory while the chat is open, not on disk: offline reading of old chats needs a local database package (see the blockers list).
- 2026-11-13: "Join" for open groups is a button on Find's Clubs tab (spec F7 lists clubs there). Closed groups are joined by invitation only.
- 2026-11-13: Compass openers and the Compass button in the Chat header arrive with Compass in Phase 6; Report on requests and in the chat menu arrives with reporting in Phase 5.
- 2026-11-13: The mock seeds a message request from a new student, Amara, so the Requests screen has something to show.

## Phase 4 (Posting)

- 2026-11-13: "More from ALU" is ordered by recency only. The spec also says "and shared context"; ranking waits until there are enough posts to tell. **Pending your confirmation.**
- 2026-11-13: "Your people" are you, the people you follow, and everyone who shares a group with you (intake, country, clubs, custom groups). In a big intake that's most of the feed; narrow it to clubs and custom groups if it feels too wide. **Pending your confirmation.**
- 2026-11-13: A Going to or Event post always creates a new event; it can't attach to one that already exists. The author starts as going. **Pending your confirmation.**
- 2026-11-13: An event's title is 3–80 characters, its place 2–80, and its date from a day ago to a year ahead.
- 2026-11-13: A share's note is the text of each `post_share` message. A share reports each target that failed (blocked, closed to messages) and still sends to the rest; the sheet keeps the failed ones picked so Send retries them with the same key.
- 2026-11-13: Replying to a post opens the DM with the post quoted above the composer; the first message goes as a `post_share` with your text, so the quote is in the chat for both of you. Replies are never public.
- 2026-11-13: A held post shows on its author's own profile with "Held for review. We'll let you know." and can't be sent or liked; nobody else sees it anywhere.
- 2026-11-13: The share sheet offers Copy link and More (the phone's own share sheet). The single-app tiles (WhatsApp, Instagram and so on) need the app to list which apps it may check for, which is a change to `ios/Runner/Info.plist` and the Android manifest: not made without your approval (see the blockers list).
- 2026-11-13: The share link is `<SHARE_LINK_BASE>/p/<id>`; `SHARE_LINK_BASE` is a build setting that defaults to a placeholder until the domain is chosen. The "Join The Network" page at that address isn't built (it lives on the web domain).
- 2026-11-13: Hashtags are highlighted but tapping one does nothing yet: the spec doesn't say where it goes, and there's no hashtag search. **Pending your confirmation.**
- 2026-11-13: The feed keeps what it has loaded when a refresh fails for want of a connection and shows a quiet "Offline" strip. Posts aren't stored on disk, so a cold start offline shows the error with Try again; storing them needs a local database package (see the blockers list).
- 2026-11-13: Post photos are picked at up to 1600 px on the long edge, quality 80 (spec F4); the server re-encodes every upload and drops its metadata, location included, so GPS never reaches storage.
- 2026-11-13: The profile tabs follow the spec's order: Posts, Media, Likes (Likes only on your own profile; the server answers 403 for anyone else's).
- 2026-11-13: "Help me write" (Compass) arrives with Compass in Phase 6; Report in the ••• menu and the pre-post check arrive with Phase 5. Feedback's icon on Home arrives with feedback in Phase 5.
- 2026-11-13: The old Events screens (host an event, event detail, comments) stay unrouted with the Network screen; events now come from posts.

## Phase 5 (Safety and feedback)

- 2026-11-13: Two staff roles. **Moderator** is Student Support: works the report queue and sees Report-type feedback. **Admin** is the product team: sees the queue and all other feedback, and only the *count* of Report feedback. Both see the Moderation screens; students get 404 for every admin route, as if they didn't exist. **Pending your confirmation.**
- 2026-11-13: Roles are set in the database by hand for the named moderators (there's no screen to grant them). See the blockers list.
- 2026-11-13: The pre-post check is a word and phrase list (English, French, Kinyarwanda, Swahili), behind a `TextClassifier` interface so an ML classifier can replace it. The phone downloads the list once a session and checks before sending; the server checks again, so an old phone or an offline list can't skip it. The list is a first draft and needs native speakers to review it. **Pending your confirmation.**
- 2026-11-13: Text is normalised the same way on both sides before matching: lower case, accents dropped, common look-alikes (0→o, 1→i, 3→e, 4→a, 5→s, 7→t, @→a, $→s), apostrophes joined, repeated letters squeezed. Words that are harmless alone appear only inside phrases.
- 2026-11-13: The nudge offers Edit post and Send for review. Sending for review holds the post and queues it for moderators at the top priority; nudges are logged as edited, sent for review or abandoned, with no text.
- 2026-11-13: A held post can only be approved or removed (not dismissed), and removing one gives no strike: the author already chose to send it for review. **Pending your confirmation.**
- 2026-11-13: The strike comes from the most serious reason among the open reports on the thing removed: threats suspend at once and go to Student Support; bullying warns, then restricts for 7 days, then suspends. Strikes last 90 days. Removing something for any other reason sends a warning without a strike. **Pending your confirmation.**
- 2026-11-13: Suspension defaults to 30 days; a moderator picks 7, 30 or 90. Restriction is 24 hours or 7 days. Expired suspensions and restrictions lift on the next request and every 10 minutes. **Pending your confirmation.**
- 2026-11-13: One action closes every open report on the same thing. Reporters only hear "We looked at your report" (never what happened to whom).
- 2026-11-13: Reporting a post hides it from you at once. Bullying asks who it's aimed at and offers Block (on) and Hide their posts (on); Hide without Block mutes them. A second report on the same thing from the same person returns the first.
- 2026-11-13: Reports are limited to 20 a day and feedback to 10 a day per student (429 with a plain message).
- 2026-11-13: Self-harm reports alert moderators straight away and the confirmation shows who to contact now. The campus security number comes from a build setting (`CAMPUS_SECURITY_PHONE`), empty until you give it. See the blockers list.
- 2026-11-13: Feedback's "Attach screen and app version" takes a picture of the screen the student was on (before the sheet opens) and uploads it as a private photo only the team can open. It sends the route, app version and build, OS, theme and palette: never message contents. The phone model needs a device-info package (blocker) and is left out until then.
- 2026-11-13: App version and build come from build settings (`APP_VERSION`, `APP_BUILD`) until a package-info package is approved.
- 2026-11-13: Feedback marked Planned or Shipped tells the student once. "Contact <university> Student Support" after a report opens Feedback with Report chosen.
- 2026-11-13: Feedback is on Home (the icon left of the bell) and in Settings → Help. Moderation is in Settings for moderators and admins only.
- 2026-11-13: The mock's demo student is a student; build with `MOCK_ROLE=moderator` (or `admin`) to see the Moderation screens against the mock.
- 2026-11-13: Reporting from a group chat's header reports the group (its id, or the conversation's when it has no group).
- 2026-11-13: Fixed in passing: the chip row (`ChoiceChipRow`) jumped back to the start when scrolled to the end, so the last chip (Report on the Feedback sheet) couldn't be reached on a phone.
- 2026-11-13: Fixed in passing: "Who can message me" said "Everyone at ALU" for every student; it now names the student's own university from the university list.

## Phase 6 (Compass)

- 2026-11-13: The LLM provider and model aren't chosen yet (spec F12, §9), so Compass runs on a rule-based model behind a `CompassModel` interface on the server: it routes requests by their words and the screen they came from, then calls the same tools an LLM would. Plugging in a provider means writing one adapter class; nothing else changes. See the blockers list. **Pending your confirmation.**
- 2026-11-13: The model's only way to data is the tools (`search_people`, `list_events`, `draft_post`, `suggest_openers`). They read public profile fields, interests, open clubs, events only where the asker went too, and public posts from the last 60 days. Never messages, private groups, blocked students or anyone with discovery off. A test seeds a private message with a unique word and checks no reply contains it.
- 2026-11-13: Guardrails run on the server before any model sees the request, so a future LLM can't skip them: refusals for insults and harassment, rating looks, finding someone's location or schedule, and anything sexual; crisis language gets a caring reply with Student Support and the emergency number, and alerts moderators (with who, never what they wrote). The pre-post check runs on every draft and opener Compass writes; a flagged one is dropped.
- 2026-11-13: Crisis contacts come from server settings (`STUDENT_SUPPORT_CONTACT`, `WELLBEING_CONTACT`, `EMERGENCY_NUMBER`) and fall back to "Your university's Student Support team" / "Your local emergency number" until you give them. See the blockers list.
- 2026-11-13: Openers for a first conversation come from their own route, `GET /compass/openers/:userId`, instead of `POST /compass/messages`, so opening a chat doesn't use one of the 30 daily questions or fill the Compass history. They're built only from what the two students really share (the same rules as intros). **Pending your confirmation.**
- 2026-11-13: The 30-a-day limit is a rolling 24 hours, counted from stored questions (so it survives restarts), plus the request throttle.
- 2026-11-13: Compass stores the question's text and screen and its reply, for 30 days, then the daily 03:00 Kigali purge deletes them; "Delete Compass history" (Compass's ••• menu and Settings → Compass) deletes them now. It never stores who an opener was for.
- 2026-11-13: Replies come as typed blocks (text, people, events, draft, openers, support) that the app draws with native widgets. Unknown block types are skipped, so the server can add new ones without breaking older apps.
- 2026-11-13: "Say hi" on a person card opens a first conversation (the DM screen); nothing is sent. "Edit and post" on a draft opens Create with the draft and its tag. Help me write in Create shows Compass's version in a card; the draft changes only if the student taps Use this.
- 2026-11-13: Long-press a Compass reply to report it (target `compass_output`); a moderator who removes it deletes the stored reply.
- 2026-11-13: "Use Compass" off hides the Chat header button, Help me write, the "Ask Compass" link on Find's empty search, and openers; the server also answers 403 `compass_off`.
- 2026-11-13: Event cards in Compass don't open anything yet: events now live on posts, and there's no single-event screen (the old one stays unrouted). **Pending your confirmation.**

## Phase 7 (Pilot hardening)

- 2026-11-13: Push goes through a `PushSender` interface on the server. Until Firebase is set up (blockers list), a stand-in logs the number of devices only, so every trigger, setting and quiet-hours rule is built and tested now; an FCM adapter replaces it in one place. The app has no push package yet (`firebase_messaging` needs your OK), so it can't get a device token; `PUT /devices` is ready for when it can. **Pending your confirmation.**
- 2026-11-13: Push text never includes what someone wrote: a lock screen isn't private. "Ama: Sent you a message.", "Tobi mentioned you." and so on. **Pending your confirmation.**
- 2026-11-13: Which messages notify (spec F15): a new message is push only (no row in the list), skipped when you muted the chat or muted the sender. A first message that needs a request notifies once as a message request. The first reply to a hi from People tells the person who said hi "they replied" (`intro_accepted`), once per chat. An @mention in a group notifies even if the group is muted, because it's addressed to you. **Pending your confirmation** (mentions in muted groups).
- 2026-11-13: A new follower notifies once per follower: unfollowing and following again doesn't notify twice.
- 2026-11-13: Likes are one row per post, updated as likes come in: "Kenny and 4 others liked your post", counting other people's likes only. A new like brings it back to unread and to the top.
- 2026-11-13: Event reminders go to everyone who RSVP'd Going, once, when the event is 1 to 2 hours away (the job runs every 15 minutes, so a missed run still reminds). The text gives the start time in Kigali ("Starts at 18:00, Hall A") rather than "in 2 hours", so it's right whenever it arrives. A held or removed post's event sends none.
- 2026-11-13: Quiet hours (22:00–07:00 Kigali by default, on) make pushes silent; they still arrive. The in-app list is unaffected. Settings shows the hours; changing the times isn't in the app yet (the server accepts them). **Pending your confirmation.**
- 2026-11-13: The notifications list keeps 90 days, then a daily 03:30 Kigali job deletes older rows. The spec doesn't say. **Pending your confirmation.**
- 2026-11-13: Tapping a notification opens what it's about: a follower's profile, the chat for replies, messages and mentions, Message requests, your profile for likes and post results, Moderation for moderators' alerts. Event reminders, report updates and feedback updates only inform (there's no single-event screen).
- 2026-11-13: Account notices and moderator alerts can't be turned off; the other ten types each have a switch in Settings → Notifications. The device-wide "Notifications" switch stays on the phone.
- 2026-11-13: The moderation SLA alert (spec §7) alerts every moderator once per priority report still open after 4 hours. Message requests now expire hourly, as §7 says (it was daily).
- 2026-11-13: Analytics (spec §8): the app batches events every 30 seconds and when it goes to the background, keeping up to 200 if offline. The server accepts only the app-side events on an allow-list, each with only its allowed props as short lowercase tokens (no names, ids or text), and drops events older than a week or from the future. Events the server can see itself (`post_created`, `report_submitted`, `feedback_submitted`, `compass_used`, `bullying_nudge_shown`, `first_message_sent`, `first_message_replied`, `streak_started`, `group_created`) are recorded by the server, so they can't be faked or counted twice. Added `notification_opened {type}`.
- 2026-11-13: Accessibility pass (spec §9): a test opens the main screens at 200% text on a phone-sized window and fails on any overflow; it found and fixed six (Home and Chat titles, the People search bar, the palette tiles, profile stats, profile chips). Another test checks every icon button on those screens has a label. TalkBack/VoiceOver on real devices still needs a person.

## Phase 8 (Profile fidelity, comments, fixes)

- 2026-11-13: **Public comments** (owner request, 13 November). The spec had replies only as private chats (F3). Posts now have public comments too; Reply still opens a private chat. Every comment runs the same bullying check as a post. A flagged comment is turned back with the nudge so the student can rewrite it; unlike a post it can't be "sent for review", since a held comment would be invisible and confusing. **Pending your confirmation.**
- 2026-11-13: A comment can be deleted by its author or by the post's author, and reported like a post (new report target `comment`; moderators can remove it). Comments from anyone blocked either way, and from suspended or deleted accounts, are hidden. Reporting a comment hides it from the reporter's open list only; the server doesn't hide reported comments.
- 2026-11-13: "Allow comments" is on by default in Create. The post's author can turn comments off or back on later from the post's ••• menu. Existing comments stay readable when comments are off. **Pending your confirmation** (on by default).
- 2026-11-13: The post author gets one notification per post for comments, batched like likes ("Zara and 2 others commented on your post"), never with the comment's text, and with its own switch in Settings → Notifications ("Comments on your posts"). Tapping it opens your profile, as likes do, since there's no single-post screen yet. **Pending your confirmation.**
- 2026-11-13: Comments are up to 500 characters, 30 a page oldest first, with a limit of 30 comments an hour per student.
- 2026-11-13: The floating nav bar sits closer to the bottom: 12 above the home indicator on phones with one (was the full safe area plus 12), 12 on phones without. Lists leave 88 at the bottom for it. **Pending your confirmation.**
- 2026-11-13: The feedback button failed silently on phones: the screenshot step used a debug-only check that throws in release builds. The check is gone and a failed screenshot no longer stops the sheet opening.
- 2026-11-13: Anyone can create an event: Find → Events now has "Create an event", which opens Create with the Event tag picked. **Pending your confirmation** (placement).
- 2026-11-13: The empty profile's "Pick a banner colour" sets your profile colour (the same one the avatar uses). The `accent-soft` banner shows only while no colour has been chosen and the profile is incomplete. **Pending your confirmation.**
- 2026-11-13: Links on a profile copy to the clipboard when tapped, because opening a browser needs a package the app doesn't have (`url_launcher`; needs your OK).


## Phase 9 (Design audit fixes, 16 November)

- 2026-11-16: Goldens draw shadows as the phone does (soft). The audit's "second shape under the avatar" was the avatar's drop shadow drawn hard-edged by Flutter's test renderer; the frame, avatar and shadow already rotate together.
- 2026-11-16: New `field-line` token for text-field edges. The audit asked for #9A94A8 (light) and #4A5585 (dark), but those measured 2.4–2.7:1, under the 3:1 WCAG 1.4.11 needs. Shipped as #857F93 and #5E6AA2 (at least 3:1 on bg, surface and sunk). Unit tests check it.
- 2026-11-16: One spacing scale: `AppSpacing` is gone, everything uses the generated `AppSpace`. Screen side padding is now 16 (`AppSpace.s4`, the spec's value), reversing the 20 the screens had used. That includes full-width list rows (clubs, events, ventures, chat) and screen bodies padded 20 on all sides, which are now 16 all round. Other vertical gaps of 20 stay 20.
- 2026-11-16: Hashtags are plain styled text until hashtag search exists, so nothing looks tappable that does nothing.
- 2026-11-16: A profile whose only venture is from the older directory shows it as the venture card's lead, without a stage pill (the old data has none). On your own profile, "Add a one-liner" opens the venture editor with that name filled in; saving creates the F18 venture.
- 2026-11-16: Photos have a text alternative (WCAG 1.1.1). Create shows an optional "Describe this photo" field (up to 120 characters) under an attached photo. In chat, picking a photo now opens a small "Send photo" sheet with the same field before it sends; dismissing the sheet sends nothing. Feed cards, chat bubbles and the full-screen viewer read the description, or "Photo shared by {name}" without one. The API stores it as a nullable `media.alt` (migration `20261116120000_media_alt`, on the API's `phase-9-photo-alt` branch), sent as `mediaAlt` and returned as `photo.alt`. Shared-post previews in chat carry no description yet (the API sends only the thumbnail URL there), so they say who shared the photo.
