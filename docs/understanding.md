# Understanding: The Network (Common Ground)

Step 1 of the build prompt. Written 12 November 2026 from the build spec
(v1.0), the Common Ground tokens and design system, the `D-` boards on the
design canvas, the Flutter app (`Prime-Cave/The-Network`, branch
`rebuild/mock-backend`) and the backend (`Prime-Cave/the-network-api`, NestJS).

## The product in one paragraph

The Network is a social app for ALU students, but its real job is narrow:
take two students who have only seen each other around (in the same intake,
club, event or country group) and get them talking by name. So almost nothing
in it is a generic social feature. People are suggested three a day, each
with one true reason ("You were both at Debate night"). "Say hi" opens a
first chat with that reason pinned and a few optional openers. Find lets you
look someone up by *where* you saw them rather than by a username you don't
know. Quiet weekly streaks keep pairs talking without pressure. Around that
sit a feed, posts with intents, groups, a QR code for meeting in person, and
an AI helper (Compass) that only ever suggests. Because it's for students
aged 17–30 at one university, safety is part of the core: ALU-only sign-in,
a bullying check before posting, report and block in two taps, a moderation
queue with strikes, and in-app feedback whose status the student can follow.

## Features

Each feature: what the student sees, the rules that govern it, and what the
backend needs. "Exists" means something reusable is already in the code.

### F1. Sign-in and account
- **Sees:** one button, "Continue with your ALU Google account". Wrong
  account: "The Network is for ALU students. Sign in with your
  @alustudent.com account." Suspended: why, until when, how to appeal.
- **Rules:** the server verifies a Google **ID token** and accepts only
  `@alustudent.com` (case-insensitive); the client check is cosmetic. Username
  = email local part, lower-cased, `[a-z0-9._]` only, max 30, collisions get
  `.2`, `.3`. Display name and photo from Google. Username change once per 30
  days; old names reserved and redirect for 30 days. Access + refresh token
  in secure storage. New users go to onboarding, returning users to Home.
- **Backend:** `POST /auth/google` (ID token), `/auth/refresh`,
  `/auth/sign-out`; refresh-token storage and rotation; suspension status.
  **Exists:** `POST /auth` takes a Google *access* token. As of today it
  checks the token's audience, requires a verified email and allows only
  `@alustudent.com`. No refresh tokens. The username generator uses the
  *full name*, not the email, so it fails the AC (`a.student`). The app has
  a simulated Google sign-in, and email-derived usernames that use `name2`
  instead of `.2` with a limit of 20.

### F2. Onboarding
- **Sees:** step 1 (programme BSE/BEL/IBT, intake, year 1–4, optional
  country), step 2: 16 interest chips; picked chips fill with the accent and
  tilt ±2°. Below them, a live tray of up to 4 tilted faces who share a
  picked interest ("Maria and Kenny are into this too" / "Nobody yet. You
  could be the first."). The button reads "Pick 3 to continue" / "Pick 2
  more" until 3 are chosen, then "Meet them" → People. Finishing adds the
  student to their intake group and offers one optional country group.
- **Rules:** at least 3 interests; tray updates within 300 ms; preview only
  shows students with discovery on.
- **Backend:** server-provided interest list (`Interest` table, not an
  enum), `PUT /me/interests`, `GET /people/preview`, auto-join the intake
  group. **Exists:** a `/enums/interests` enum of 30 values that don't match
  the 16, and `User.interests String[]`. The app's onboarding collects
  programme, intake and country plus a venture step; per the spec the venture
  moves to the profile checklist.

### F3. Home feed
- **Sees:** "The Network" title, feedback and bell icons (warm unread dot);
  the "Meet today" intro card (warm badge, 58 px tilted face, one reason,
  Later / Say hi; Later collapses it to a strip); posts from people you
  follow and your groups; "You're caught up with your people", then "More
  from ALU". Infinite scroll, pull to refresh. Loading = 3 skeletons;
  empty = "Your feed fills up as you follow people and join groups" + "Meet
  people"; offline = cached posts and a quiet "Offline" strip.
- **Rules:** PostCard actions: Like (optimistic, pop animation), Reply
  (opens a *private* chat quoting the post; there are no public reply
  threads), Send (F5), ••• (Report, Hide, Block, Copy link). A hidden post
  leaves with an Undo toast. Never show posts by people I blocked or who
  blocked me, or held posts.
- **Backend:** `GET /feed` with cursor, page size 20 and a `caughtUpIndex`;
  ranking for "More from ALU" (recency + shared context); likes; post hides.
  **Exists:** posts, reactions (likes) and a feed in both codebases; the app
  has pull to refresh, paging and optimistic likes. Missing: caught-up split,
  hides, block filtering, held status.

### F4. Create a post
- **Sees:** full-screen sheet: Cancel, "To everyone at ALU", a swipeable row
  of 12 intent chips (the lead line becomes "Looking for…" and the
  placeholder changes), text with a counter from 250 to 300, one photo,
  "Help me write", and the note "Replies come to your chat, not a public
  thread." Going to / Event posts create or link an event.
- **Rules:** photos ≤1600 px long edge, JPEG q80, EXIF stripped. The
  pre-post check runs on the device (a server-provided multilingual word
  list that normalises leetspeak and repeated letters) **and** on the server
  (classifier). If either flags it, a `danger` nudge appears: "This could
  hurt someone…", with Edit post / Send for review. Send for review saves it
  as `held` (seen by nobody but the author and moderators). Every nudge and
  its outcome is logged.
- **Backend:** `POST /posts` returning `published | held`, the `Intent`
  table, signed media upload, server-side EXIF stripping, the classifier,
  held posts in the moderation queue. **Exists:** posts with media (one-time
  Supabase upload URLs, compression queue), hashtag parser in the app.
  Missing: intents, held status, word list, classifier, nudge logging.

### F5. Send a post to friends
- **Sees:** bottom sheet with the post preview, "Search people and groups",
  a grid of recent chats (tilted faces, multi-select with an accent check).
  With a selection: "Add a note (optional)" and "Send to N". Without one: OS
  share tiles (only installed apps). Confirmation "Sent to Maria and 2
  others" + "Open chats".
- **Rules:** sends a `post_share` message into each conversation, creating
  DMs as needed; a DM to a stranger goes as a message request. Idempotent on
  retry. The public link `https://[domain]/p/<id>` shows a "Join The
  Network" page to non-students and never shows a non-public post.
- **Backend:** `POST /posts/:id/share` with an idempotency key, a link
  preview page on the web domain. **Exists:** a `Shares` table (reposts), not
  the same thing.

### F6. People: today's three
- **Sees:** "People" + an AI sparkle (pilot: "Coming soon", logs taps), a
  search bar into Find, a deck of 3 intro cards (two ghost cards tilted
  behind; "1 of 3"; 76 px face; name; `@handle · programme`; pinned reason;
  one-line bio; up to 3 shared interests; Not today / Say hi; swipe left or
  right with matching buttons). After three: "That's today's three. Three
  new people tomorrow." + Find someone. A log of today's actions.
- **Rules:** a daily job at 06:00 Kigali scores candidates (same event in
  the last 14 days +50, same club +30, same intake +25, same country group
  +15, each shared interest +5 up to +15), picks the top 3 *with diversity*,
  and excludes connected, blocked either way, hidden, "Not today" in the
  last 30 days, discovery off and suspended students. The reason line is the
  highest-scoring context *that is true for both*. Home's Meet today = the
  first of the three.
- **Backend:** `Intro` table, the daily job, `GET /intros/today`, skip and
  say-hi (returns a conversation). **Exists:** `GET /recommendations/friends`
  (to read), BullMQ and `@nestjs/schedule` for the job.

### F7. Find someone you've seen around
- **Sees:** search as you type (250 ms debounce, 2+ characters); otherwise
  "Where did you see them?" with Intakes · Clubs · Country · Events text
  tabs, a chip row of places, a note, and a 3-column grid of tilted faces.
  Defaults to your own intake. Empty search offers Compass.
- **Rules (server-side):** intake, club and country lists show only
  discovery-on members. **An event's attendee list is visible only to other
  attendees, and only for 14 days after the event** (others get 403). Never
  show anyone in a block relationship either way. Search p95 < 500 ms.
- **Backend:** `GET /search/users`, `GET /places?category=`,
  `GET /places/:id/people`. **Exists:** user search (`GET /users`),
  `EventAttendee`, clubs, memberships; the app has a Search screen.

### F8. Profiles
- **Someone else's:** banner in their profile colour, ••• (Report, Block,
  Share), a 100 px avatar that drops in, name, handle, programme/year badge,
  bio, the shared-context card, their venture card, Say hi + Follow, inline
  "128 Followers · 71 Following" (no streak count), Posts · Media.
- **Yours:** QR button, Edit, Settings, interests, venture, "Followers ·
  Following · Streaks" (Streaks links to Chat), Links and More info, Posts ·
  Likes · Media; **Likes only ever returned to you.**
- **Empty profile:** banner prompt, dashed Photo slot, checklist "Help
  people know it's you" (N of 5: photo, one line, 3 interests, venture,
  intake and clubs), server-computed, each row deep-links, hidden for good
  once all five are done.
- **Rules:** profile colour is one of the 12 `person-*` colours.
- **Backend:** `GET /users/:username` with `sharedContext` and
  `relationship`, `PATCH /me`, follow, posts by tab, completeness.
  **Exists:** profile endpoints (`/profile/me`, `/profile/:username`,
  avatar and banner uploads), follows (`Connection`); the app has both
  profiles with tabs. Missing: shared context, relationship block, profile
  colour, completeness, the Likes privacy rule on the server.

### F9. Add someone in person (QR)
- **Sees:** sheet "Scan their code / Show my code". Show: full-screen in
  the accent, a white card tilted -2° with face, name, handle and QR, screen
  brightness raised. Scan: viewfinder with corner marks and a moving line;
  camera permission explained first, with a settings button if denied. A
  successful scan: haptic tick, their card, View profile / Follow / Say hi.
- **Rules:** the code holds `thenetwork://add/<token>`, a server-signed
  token valid 10 minutes that refreshes while open. Never a raw id or email.
  Expired: "This code has expired. Ask them to refresh it." Blocked: 403.
  Scanning with the phone camera deep-links into the app or the web join
  page.
- **Backend:** `QrToken`, `GET /me/qr-token`, `POST /qr/resolve`, an hourly
  clean-up. Nothing exists yet.

### F10. Chat
- **Lists:** "Chat" + quiet Compass button; segmented tabs Favourites ·
  Chats · Archived · Groups (opens on Favourites). **Placement rule: each
  conversation is in exactly one tab, decided in order: Archived, then
  Favourites, then Groups, then Chats.** An accent dot on a non-selected tab
  with unread (never Archived). Chats tab has the Message requests row and
  the "How streaks work" explainer. Groups tab: Create a group, then Class,
  Country ("· you can be in one"), Clubs. Rows: 50 px face, bold when
  unread, preview, StreakChip (DMs), unread dot; ••• or long-press for
  Favourite and Archive; swipe left to archive; every move shows a toast with
  Undo. Archived stays archived on new messages **except an @mention**,
  which surfaces it with a badge.
- **Requests:** a first message from someone you don't follow and haven't
  chatted with is a request (sender, shared context, message; Accept /
  Delete / Report). One message until accepted; expires after 30 days.
- **Conversation:** header with ••• (View profile, Mute, Report, Block);
  first-chat context card; up to 3 Compass openers before the first message
  (tap fills the composer, never sends; hidden once you type); my bubbles
  accent, theirs surface, system messages centred in accent-soft; types
  text, photo, post_share, system; typing indicator; delivered only (**no
  read receipts**); realtime with a 10 s polling fallback; offline reading
  and a send queue with `clientId` dedupe.
- **Groups:** roles owner/moderator/member; kinds intake, country, club,
  interest, study, custom. **One country group per student (server unique
  constraint, 409 otherwise)**, with "You're in Nigerians at ALU. Leave it
  and join Kenyans at ALU?". Intake groups are automatic and can't be left
  (only muted). Students can't create intake or country groups.
- **New group:** name 3–40 characters, unique among open groups ignoring
  case, live initial tile; "Anyone at ALU can find and join" (default on);
  add people; "Create group"; "<name> is live". No kind picker; open → kind
  `club`, closed → `custom`.
- **Backend:** per-member favourite/archived/muted/request state, message
  types and `clientId`, requests, group kinds, roles and constraints,
  realtime events (`message.created`, `typing`, `conversation.updated`,
  `streak.updated`). **Exists:** `Conversation`, `Message`, `UnreadCount`,
  socket.io `/conversations` namespace with typing and read events, a bare
  `Group` table, `Club` + generic `Membership`. The app has Direct and
  Groups sections, country groups derived from the profile, club groups,
  and failed-send handling ("Not sent" with Send again / Delete).

### F11. Weekly streaks
- **Rules:** DMs only. A week runs Monday 00:00 to Sunday 23:59 Kigali. A
  week counts if **both** sent at least one message. Length = consecutive
  counted weeks ending this week or last. Miss one week → "Paused"; miss a
  second → ends quietly. At 1 week a system message: "You both messaged this
  week. Streak started." **Never a notification, never a countdown, only the
  two people see it**, and if either turns streaks off it is hidden for both.
  "Streaks" on your own profile = active, not paused.
- **Backend:** `Streak` row per pair, updated on send, plus a Monday 00:05
  roll-over job. Nothing exists. Unit tests for the four cases in the AC.

### F12. Compass
- **Sees:** chat-like screen with the tagline "Points you to people. Never
  talks for you.", starter prompts, people cards with Say hi, event cards, a
  draft card with "Edit and post", and the permanent footer "Compass is AI
  and can get things wrong. It can't see your private chats."
- **Rules:** reads only public profile fields, interests, open-group
  memberships, event attendance where the asker also attended, and public
  posts. Never private messages, private groups, blocked users or anyone
  with discovery off. Never sends, follows, joins or posts. Refuses insults,
  rating looks, finding someone's location or schedule, sexual content about
  students; on self-harm language responds with care, shows support and
  emergency contacts and flags for a human. Drafts go through the bullying
  check. 30 requests per student per day. History kept 30 days, deletable.
- **Backend:** `POST /compass/messages` calling an LLM with backend-run
  tools (`search_people`, `list_events`, `draft_post`, `suggest_openers`),
  structured JSON replies, history, purge job, rate limit. Nothing exists;
  the provider is a placeholder.

### F13. Safety: report, block, moderation
- **Report sheet:** from ••• on any post, profile, message, group,
  conversation header or Compass output. Seven reasons; Bullying, Threats
  and Self-harm marked "Checked first". Bullying asks "Who is it aimed at?"
  with Block and Hide their posts both **on** by default; "Something else"
  asks for 3–500 characters; others send at once. Confirmation with review
  times ([24 h] bullying, [48 h] others), what happened, and "Contact ALU
  Student Support" (opens Feedback with Report preselected). Self-harm also
  shows support contacts right away and alerts the on-call moderator.
- **Block:** mutual invisibility everywhere (profile 404, no DMs, gone from
  People, Find, Compass, feed, search), silent; existing DM hidden. Hide one
  post, or mute an author without blocking. Unblock in Settings.
- **Moderation:** queue by priority (bullying/threats/self-harm first, then
  report count and age), held posts in the same queue; actions dismiss,
  remove, warn, restrict 24 h/7 d, suspend, escalate. Strikes: 1st bullying
  → removed + warning; 2nd within 90 days → 7-day restriction; 3rd →
  suspension + referral; threats → immediate suspension. The reporter is
  told it was resolved, never what happened to the other person. A report
  is never visible to the reported user. Audit-logged admin for named
  moderators; SLA dashboard.
- **Backend:** `Report`, `ModerationAction`, `Strike`, `Block`, `Mute`,
  `PostHide`, admin endpoints and a web admin, SLA alert job. **Exists:**
  `Connection` can hold `BLOCKED` (one row per pair, so a block replaces a
  follow), and an `AuditLog` table. No reports, moderation or admin.

### F14. Pilot feedback
- **Sees:** sheet with a "Pilot" label, "Tell us how it's going", five type
  chips (Something broke, An idea, I like this, Confusing, Report), 3–1000
  characters, "Attach screen and app version" (on; never message contents).
  Report shows the campus security number and "Send to Student Support".
  After sending: "Got it. Thank you." and "Your feedback" with status pills
  Sent / Read / Planned / Shipped.
- **Rules:** Report-type feedback goes to Student Support (email + admin
  queue) and is hidden from the product team except counts. Shipped sends one
  notification. An item appears in the admin list within 5 s.
- **Backend:** `Feedback`, `POST /feedback`, `GET /me/feedback`, admin list
  and status changes, CSV export. Nothing exists.

### F15. Notifications
- **Types:** new follower, intro accepted, message request, message (push,
  respects mute), group mention, likes (batched), post approved/held,
  report resolved, feedback Planned/Shipped, event in 2 hours. **Never**
  streak reminders, "you haven't posted", follower counts. Quiet hours
  22:00–07:00 Kigali. Per-type settings.
- **Backend:** push provider and device tokens, batching, quiet hours.
  **Exists:** `Notification` table, a socket.io `/notifications`
  namespace; the app has a notifications screen grouped by day.

### F16. Settings
Appearance (4 palettes with preview, System/Light/Dark), Profile (username
with the 30-day rule, profile colour, banner, ≤3 links, More info), Privacy
(discovery, streaks, who can message me, blocked, muted), Compass (use,
delete history), Notifications (per type, quiet hours), Help (feedback,
community rules, Student Support, About), Account (sign out, download my
data, delete with 30-day grace). **Exists:** a Settings screen with a dark
mode switch, notification preference and log out; several rows are "Soon".

### F17. Events
Created from Going to / Event posts or by group admins; "Going" with a
count; attendance = RSVP. Shown in Find → Events to attendees for 14 days,
and in Compass "What's on". **Exists:** `Event` + `EventAttendee` + RSVP
routes on the backend; the app has a full Events section (Upcoming, Going,
Hosting, Past, capacity, cancel, comments) built last week.

### F18. Ventures
Name ≤40, one-liner ≤80, stage (Idea, Building, Pilot, Launched, Paused),
optional logo (else an initial tile tilted 4°), link, "Looking for" ≤80.
One per student in the pilot; a card on both profiles; edited from Edit
profile and the checklist; searchable by Compass. **Exists:** `Venture` on
the backend and a full Ventures directory in the app, both with different
fields (kind, category, description, contacts).

## What already exists, and what's missing

### Flutter app (`Prime-Cave/The-Network`)
**Keep:** the architecture the spec asks for: feature folders, Cubits,
go_router with a `StatefulShellRoute`, repository interfaces with
`MockBackend`, optimistic updates with rollback, the four screen states, 30
test files. Reusable as-is or nearly: chat (lists, thread, failed sends),
country and club group membership logic, follow, profile tabs, feed paging,
notifications, search, the hashtag parser, onboarding steps, formatters.

**Replace or restyle:** the theme (one palette + dark, Open Sans via
`google_fonts`) → generated tokens, 8 themes, bundled Bricolage Grotesque +
Inter; avatars (circles) → tilted rounded squares; the bottom bar → floating
nav with Home, People, Create, Chat, You; the Network tab (Ventures, Clubs,
Events) → People, with ventures moving onto profiles, clubs becoming groups
of kind `club`, and events feeding Find and Compass; the landing tab (Chat)
→ Home; usernames (3–20, `name2`, unlimited changes) → max 30, `.2`, once
per 30 days.

**Missing:** tokens generator, core widgets (§3.7), motion utilities,
`AppConfig.backend = mock | live` and every live repository, real Google
sign-in and secure token storage, People, Find, QR, Create with intents and
the nudge, Share, message requests, favourites/archive tabs, streaks,
Compass, report/block/hide, feedback, profile checklist and colour, ARB
strings, golden and integration tests.

### Backend (`Prime-Cave/the-network-api`)
**Keep:** NestJS 11 + Prisma 6 + Postgres, BullMQ on Redis, `@nestjs/schedule`
for cron jobs, socket.io gateways (`/conversations`, `/notifications`,
`/events`), Supabase storage with one-time upload URLs and a compression
queue, Swagger at `/api`, Sentry, the error filter, the auth guard, Docker
local setup. Tables that map onto the spec: `User`, `Post`, `PostMedia`,
`Reaction`, `Connection`, `Conversation`, `Message`, `UnreadCount`, `Event`,
`EventAttendee`, `Venture`, `Club`, `Membership`, `Notification`,
`AuditLog`.

**Missing:** refresh tokens and ID-token sign-in; `Interest`, `Intent`,
`Intro`, `Streak`, `QrToken`, `MessageRequest`, `Report`,
`ModerationAction`, `Strike`, `Feedback`, `CompassMessage`, `Block`,
`Mute`, `PostHide`, `DeviceToken`, `AnalyticsEvent`; per-member chat state,
message types and `clientId`; group kinds and the country constraint; post
`held` status; rate limiting; push; the admin tool; all eight jobs in §7.
Several existing modules are outside the pilot and can stay unused (topic
rooms, icebreakers, announcements, reviews, products, nations, statuses).

## Risks and unknowns

1. **Access rules in the backend** need tightening before launch. Done in
   Phase 0.
2. **The backend test suite mostly doesn't run.** Jest can't load the
   ESM-only `file-type` package, and most generated specs have no providers;
   a full run is killed for memory. Phase 0 has to make it run before "every
   AC has a test" means anything.
3. **Large data-model migration.** Chat needs per-member state, message
   types, requests and group kinds; `Connection` mixes follows and blocks in
   one row per pair. Pilot data is empty, so migrations can be destructive,
   but the existing GLOBE-TECH shape is substantial.
4. **Paid services under a "free tools" constraint.** Compass (LLM) and the
   moderation classifier cost money per call; push on Android realistically
   means Firebase Cloud Messaging, which conflicts with your earlier "no
   Firebase" rule.
5. **Rate limiting** needs a package (`@nestjs/throttler`); none exists.
6. **Testing on Android.** Only the iOS simulator has been used so far; the
   spec's manual pass and performance targets are Android-first.
7. **Hosting sleeps.** Heroku Eco dynos sleep after 30 minutes, which stops
   the 06:00 intros job and the Monday streak roll-over, and drops sockets.
   The pilot needs an always-on dyno or an external scheduler to wake it.
8. **Multilingual bullying detection** (English, French, Kinyarwanda,
   Swahili, code-switching) is hard to do well with a word list alone.
9. **Spec vs earlier decisions** (recorded in `docs/decisions.md` once
   building starts): Home replaces Chat as the landing tab; People replaces
   the Network tab built last week; touch targets stay at 48 px (your rule;
   the design system's 44 is a minimum, so 48 satisfies both); post photos
   become 4:3 in the card instead of Instagram shapes; usernames follow F1.

## Placeholders (spec §11) and proposed defaults

| Placeholder | Proposed default until you decide |
|---|---|
| Pilot size and cohort | 40 students, config value `pilotSize` |
| Review times | 24 h bullying, threats, self-harm; 48 h others |
| Campus security number | **No default; blocks pilot launch.** Config value, shown as "Ask your RA" until set |
| ALU Student Support contact / email | **No default; blocks launch.** Config value |
| Wellbeing contact | **No default; blocks launch.** Config value |
| Local emergency number | 112 (Rwanda), please confirm |
| Moderators and rota | You as the only moderator in development |
| Compass LLM and model | Anthropic Claude behind a provider interface; a mock provider until chosen |
| Moderation classifier | The same LLM with a moderation prompt, behind an interface; on-device word list first |
| Web domain | A free domain from the Student Pack; `thenetwork.example` in config until then |
| Push provider | Behind an interface; nothing sends until decided (see questions) |
| Data region | EU (Heroku `eu`, Supabase Frankfurt), the closest supported to Rwanda |
| People-header AI sparkle | "Coming soon" toast + `ai_sparkle_tapped`, as the spec says |
