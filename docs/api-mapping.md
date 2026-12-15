# API mapping: spec → the-network-api

Every API in the build spec, mapped onto the backend as it is today
(`Prime-Cave/the-network-api`, NestJS 11, Prisma, Postgres). Paths change to
fit the backend; behaviour stays as the spec says.

## Conventions (what the backend does today, and what we adopt)

| Topic | Today | Adopted for new work |
|---|---|---|
| Base path | No global prefix; Swagger at `/api` | Keep no prefix (the app already calls bare paths). Reserve `/admin/*` for moderator endpoints. |
| Auth | `AuthGuard` reads `Authorization: Bearer <jwt>`; `@CurrentUser()` gives `{sub, email}`. Access token only. | Same guard. Add a short-lived access token (15 min) + rotating refresh token (30 days, hashed in a `RefreshToken` table). New `AdminGuard` checks a `role` on User. Every new controller is guarded by default; public routes are listed explicitly. |
| Errors | `CatchExceptionsFilter` → `{timestamp, path, message, stack}`; `stack` only outside production | Keep the shape; add an optional machine-readable `code` (e.g. `COUNTRY_GROUP_EXISTS`, `QR_EXPIRED`, `RATE_LIMITED`) so the app never parses message text. |
| Pagination | `page` + `limit`, response shape differs per module (`totalNotifications`, plain arrays, …) | Spec lists that need it (feed, chats, messages, places, profile tabs) use **cursor**: `?cursor=&limit=` → `{items, nextCursor}`. Cursor = opaque base64 of `(createdAt, id)`. Older page/limit endpoints stay until the app stops calling them. |
| IDs | UUID strings | Same. |
| Validation | DTOs with class-validator in most modules; some handlers take `@Body() dto: any` | All new endpoints use typed DTOs with whitelist validation. |
| Realtime | socket.io namespaces `/conversations`, `/notifications`, `/events`; events named `message:new`, `user:typing`, … | Keep socket.io and the colon style; map the spec's names below. Auth via the same JWT in the handshake. |
| Rate limits | None | `@nestjs/throttler` (needs approval) on posts 10/h, messages 60/min, reports 20/day, Compass 30/day. 429 with `code: RATE_LIMITED`. |
| Media | `GET /storage?ext=` → one-time Supabase upload URL + `TemporaryMedia` row; a BullMQ job compresses and moves it | Keep; the spec's `POST /media` maps here. Add EXIF stripping and WebP thumb/full sizes to the job. |

Legend: **Exists** = works today; **Change** = exists but must change;
**New** = to build. Phase = spec §10.

## F1. Sign-in (Phase 0)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `POST /auth/google {idToken}` | `POST /auth/google` | **New** (replaces `POST /auth`) | Verify the ID token with `google-auth-library` (already a dependency via googleapis) against the allowed client IDs; require `email_verified` and `@alustudent.com`. Returns `{accessToken, refreshToken, user, isNew}`. Suspended → 403 with `{code: SUSPENDED, until, reason}`. |
| `POST /auth/refresh` | `POST /auth/refresh` | **New** | Rotates; reuse of an old token revokes the family. |
| `POST /auth/sign-out` | `POST /auth/sign-out` | **New** | Revokes the refresh token and the device token. |
| — | `POST /auth` (access token) | **Change → remove** | Kept until the app moves to ID tokens. |
| — | `GET /auth/token` | Exists (dev only) | Already off unless `ALLOW_EMAIL_LOGIN=true` outside production. |

## F2. Onboarding (Phase 1)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `GET /interests` | `GET /interests` | **New** | `Interest` table seeded with the 16; replaces `/enums/interests` for the app. |
| `PUT /me/interests {ids[]}` | `PUT /profile/me/interests` | **New** | ≥3 ids. Mirrors to `User.interests` until that column is dropped. |
| `GET /people/preview?interests=` | `GET /people/preview` | **New** | ≤4 summaries, discovery-on only, excludes blocks. |
| programme/intake/year/country | `PUT /profile/me` | **Change** | Programme enum has 5 values, spec has 3 (see questions). Adds `year`; joining the intake group happens server-side on completion. |

## F3. Home feed (Phase 4)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `GET /feed?cursor=` | `GET /feed` | **New** | `{items, nextCursor, caughtUpIndex}`; filters blocks both ways, hidden posts, held/removed posts. `GET /posts` stays for admin/legacy. |
| `POST/DELETE /posts/:id/like` | `POST/DELETE /posts/:id/like` | **New** (thin wrapper) | Uses the existing `Reaction` table (`LikeableType=POST`); idempotent. `/reactions` CRUD stays but the app stops using it. |
| `POST /posts/:id/hide` | `POST /posts/:id/hide` | **New** | `PostHide` row; `DELETE` for Undo. |

## F4. Create a post (Phase 4, check in Phase 5)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `POST /media` (signed upload) | `GET /storage?ext=` | **Exists** | Response already has `{url, key, publicUrl}`; the media id is the `TemporaryMedia` id. Add EXIF strip + sizes. |
| `POST /posts {text, intentId?, mediaId?, event?}` | `POST /posts` | **Change** | Add `intentId`, `event`, ≤300 chars, one photo; run the classifier; return `{post, status: published\|held, reason?}`. Remove `ownerType`/privacy options the pilot doesn't use from the app's calls. |
| `GET /intents` (implied by F4) | `GET /intents` | **New** | `Intent` table with label + placeholder + order. |
| Word list for the device check (implied) | `GET /moderation/wordlist` | **New** | Versioned, cached by the app. |

## F5. Share (Phase 4)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `POST /posts/:id/share {conversationIds[], userIds[], note}` | same | **New** | Header `Idempotency-Key`; creates DMs or requests as needed, sends `post_share` messages. Unrelated to the existing `Shares` (repost) table. |
| Public link `/p/:id` | web domain, not the API | **New** | Static "Join The Network" page; only public posts show a preview. |

## F6. People (Phase 2)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `GET /intros/today` | `GET /intros/today` | **New** | Reads rows made by the 06:00 job. |
| `POST /intros/:id/skip` | same | **New** | Sets state, 30-day exclusion. |
| `POST /intros/:id/say-hi` → `{conversationId}` | same | **New** | Opens or reuses a DM with the reason pinned. |
| — | `GET /recommendations/friends` | Exists | Not used; its scoring may be reused inside the job. |

## F7. Find (Phase 2)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `GET /search/users?q=` | `GET /search/users` | **New** (replaces `GET /users` for the app) | Prefix match on name/username with a trigram index; blocks excluded. |
| `GET /places?category=` | `GET /places` | **New** | Event category lists only events I attended in the last 14 days. |
| `GET /places/:id/people?cursor=` | `GET /places/:category/:id/people` | **New** | Category in the path because ids come from different tables. Event: 403 unless I attended and within 14 days. |
| — | `GET /events/:id/attendees` | **Change** | **Today any signed-in user can read any attendee list.** Must apply the same attendee-only, 14-day rule. |

## F8. Profiles (Phase 1)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `GET /users/:username` | `GET /profile/:username` | **Change** | Add `sharedContext`, `relationship {following, followedBy, blockedByMe, conversationId}`, profile colour, venture. Blocked → 404. Old usernames redirect for 30 days. |
| `GET /me` | `GET /profile/me` | Exists | Add settings fields. |
| `PATCH /me` | `PUT /profile/me` | **Change** | Partial update; username once per 30 days; `profileColor`, links ≤3. |
| — | `PATCH /user/:id` | **Remove** | Replaced by `PATCH /me`. |
| `POST/DELETE /users/:id/follow` | `POST /connections`, `POST /connections/unfollow` | **Change** | Add `POST/DELETE /users/:id/follow` on top of `Connection(FOLLOWING)`; keep the old routes until the app moves. |
| `GET /users/:id/posts?tab=` | `GET /users/:id/posts` | **New** | `likes` tab only for `:id == me`, else 403. |
| `GET /me/profile-completeness` | `GET /profile/me/completeness` | **New** | `{done, total: 5, items[]}`. |
| Avatar / banner | `POST/DELETE /profile/avatar`, `/profile/banner` | Exists | |

## F9. QR (Phase 2)

| Spec | Backend path | Status |
|---|---|---|
| `GET /me/qr-token` → `{token, expiresAt}` | `GET /qr/token` | **New** (signed, 10 min) |
| `POST /qr/resolve {token}` | `POST /qr/resolve` | **New** (404 expired/invalid, 403 blocked) |

## F10. Chat (Phase 3)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `GET /conversations?tab=&cursor=` | `GET /conversations` | **Change** | Add `tab` with the placement rule server-side (Archived > Favourites > Groups > Chats); cursor. |
| `GET /conversations/unread-summary` | same | **New** | Per-tab booleans; Archived never flagged except @mentions. |
| `PATCH /conversations/:id {favourite?, archived?, muted?}` | same | **New** | Per-member row (`ConversationMember`) replaces the implicit many-to-many. |
| `GET /conversations/:id/messages?cursor=` | same | **Change** | Today `GET /conversations/:id` returns messages inline. |
| `POST /conversations/:id/messages {clientId, type, …}` | same | **Change** | Today `POST /conversations/:id {content}`. Add type, `clientId` unique per sender (retry returns the existing message), request rules, streak update, rate limit. |
| `POST /conversations/dm {userId}` | same | **New** | Returns existing DM or creates one (as a request if needed). |
| `GET /requests`, `POST /requests/:id/accept\|delete` | `GET /conversations/requests`, `POST /conversations/requests/:id/accept\|delete` | **New** | Grouped under conversations. |
| `POST /groups {name, open, memberIds[]}` | `POST /groups` | **New** | Kind `club` if open, `custom` if closed. Name unique among open groups, case-insensitive. Clubs move here; `/clubs` stays read-only until the app switches. |
| `POST /groups/:id/join`, `/leave`, `/members` | same | **New** | Second country group → 409 `COUNTRY_GROUP_EXISTS` with the current group in the body. Intake groups can't be left (409). |
| `GET /groups?kind=` | `GET /groups` | **New** | |
| Mark read (implied) | `POST /conversations/:id/read` | **Change** | The old `mark-as-read/:id` route is commented out. Read state stays private (no receipts). |
| Realtime `message.created` | `/conversations` → `message:new` | Exists | Payload gains `type`, `clientId`. |
| Realtime `typing` | `/conversations` → `user:typing` | Exists | |
| Realtime `conversation.updated` | `/conversations` → `conversation:update` | Exists | |
| Realtime `streak.updated` | `/conversations` → `streak:update` | **New** | Sent only to the two members. |

## F11. Streaks (Phase 3)
No endpoints of their own: streak state rides on each DM in
`GET /conversations` and on `GET /profile/me` (count of active streaks).
The Monday job and send-time update live in a `StreaksService`.

## F12. Compass (Phase 6)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `POST /compass/messages` | same | **New** | SSE stream when supported, JSON otherwise. Tools run in the backend with the asker's permissions. 30/day. |
| `GET /compass/history` | same | **New** | |
| `DELETE /compass/history` | same | **New** | |

## F13. Safety (Phases 1 and 5)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| `POST /reports` | same | **New** | Priority computed server-side; `block`/`hideAuthor` applied in the same transaction. 20/day. |
| `POST /blocks {userId}`, `DELETE /blocks/:userId`, `GET /blocks` | same | **New** | Separate `Block` table so blocking no longer overwrites a follow in `Connection`. Removes follows both ways. |
| `POST /mutes {userId}` (+ `DELETE`, `GET`) | same | **New** | |
| `GET /admin/reports?status=` | same | **New** | `AdminGuard`; sorted by priority then count then age; held posts included. |
| `POST /admin/reports/:id/actions` | same | **New** | Applies the strike policy; writes `AuditLog`; notifies the reporter "resolved" only. |

## F14. Feedback (Phase 5)

| Spec | Backend path | Status |
|---|---|---|
| `POST /feedback` | same | **New** |
| `GET /me/feedback` | `GET /feedback/mine` | **New** |
| `GET /admin/feedback?type=&status=` | same | **New** (Report type hidden except counts for non-support roles) |
| `PATCH /admin/feedback/:id` | same | **New** (Shipped → one notification) |
| CSV export | `GET /admin/feedback.csv` | **New** |

## F15. Notifications (Phase 7)

| Spec / need | Backend path | Status | Notes |
|---|---|---|---|
| List my notifications | `GET /notifications` | **Change** | **Today `GET /notifications/user/:userId` lets anyone read anyone's.** Replace with the current user only; cursor. |
| Unread count | `GET /notifications/unread-count` | **Change** | Same fix. |
| Mark read | `PATCH /notifications/:id/read`, `PATCH /notifications/read-all` | Exists | Check ownership on `:id`. |
| Debug routes | `GET /notifications/test-gateway`, `debug/:userId`, `POST /notifications` | **Remove** | Not for production. |
| Device token | `POST /devices`, `DELETE /devices/:token` | **New** | |
| Per-type settings + quiet hours | `PATCH /profile/me/settings` | **New** | |

## F16. Settings (Phase 1)
`GET/PATCH /profile/me/settings` holds palette, theme mode, discovery,
streaks, who-can-message, Compass on/off, notification types and quiet
hours. Blocked and muted lists use F13's endpoints. Account:
`GET /profile/me/export` (download my data), `DELETE /profile/me` (30-day
grace).

## F17. Events (Phase 4)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| Create from a post | inside `POST /posts {event}` | **New** | Uses the existing `Event` table. |
| Going / not going | `POST /events/:id/rsvp`, `DELETE /events/:id/rsvp` | Exists | |
| Event lists | `GET /events`, `/events/my`, `/events/subscribed` | Exists | |
| Attendees | `GET /events/:id/attendees` | **Change** | Attendee-only, 14 days (see F7). |

## F18. Ventures (Phase 1)

| Spec | Backend path | Status | Notes |
|---|---|---|---|
| Read on profile | inside `GET /profile/:username` | **Change** | |
| Create/edit (one per student) | `PUT /profile/me/venture`, `DELETE /profile/me/venture` | **New** | Adds `oneLiner`, `stage`, `lookingFor`; maps old `description` → `oneLiner` (truncated) in the migration. The `/ventures` directory routes stay unused. |

## Analytics (Phase 7)

| Spec | Backend path | Status |
|---|---|---|
| `POST /analytics/events` (batched) | same | **New**; a DTO allow-list of event names and prop keys so message text can't get in. |

## Jobs (spec §7)
All new, as `@nestjs/schedule` crons with `timeZone: 'Africa/Kigali'`,
except the daily intros, which run as a BullMQ job fan-out because they touch
every student. Restriction expiry also re-checks on each request so a sleeping
dyno can't leave someone restricted past their end time.

## As built in Phase 1

The backend's ALU-Globe modules were retired (see `decisions.md`), so the
"Today" columns above no longer apply to these rows. What the app calls now:

| Spec | Backend | Notes |
|---|---|---|
| `GET /me` | `GET /me` | Profile plus `settings`, `stats {followers, following, streaks}`, `usernameChangeAvailableAt`. Replaces `/profile/me`. |
| `PATCH /me` | `PATCH /me` | Names, bio, colour, banner, links (≤3, http/https only), programme, `intakeMonth`, year, country, privacy, palette, theme, notification preferences. |
| `PUT /me/interests` | `PUT /me/interests {ids}` | ≥3. |
| (onboarding) | `POST /me/onboarding {programme, intakeMonth, year, countryCode?, interestIds}` | Joins the intake group. |
| (F16 username) | `PATCH /me/username`, `GET /me/username-available?username=` | 409 `username_taken`, 400 `username_cooldown`. |
| (avatar) | `PUT /me/avatar {mediaId}`, `DELETE /me/avatar` | |
| (F18) | `PUT /me/venture`, `DELETE /me/venture` | |
| `GET /me/profile-completeness` | same | `{items:[{id, done}], done, total, hidden}`. |
| `GET /users/:username` | `GET /users/:idOrUsername` | 404 if blocked either way, deleted, or unknown. Old usernames resolve for 30 days. |
| `POST/DELETE /users/:id/follow` | same | |
| `GET /people/preview?interests=` | same | ≤4, discovery on, no blocks. |
| (F13 block) | `POST /blocks {userId}`, `DELETE /blocks/:userId`, `GET /blocks` | Same pattern for `/mutes`. |
| (F10.4) | `POST /groups/country {countryCode, confirmLeave?}` | 409 `country_conflict` with the current group. |
| (groups) | `GET /groups?kind`, `POST /groups`, `PATCH /groups/:id`, `POST /groups/:id/join`, `POST /groups/:id/leave`, `POST /groups/:id/members`, `DELETE /groups/:id/members/:userId`, `PATCH /groups/:id/members/:userId` | Intake groups can't be left. |
| `POST /media` | `POST /media {scope}` → `{mediaId, uploadUrl}`, then `POST /media/:id/complete` | The app uploads straight to storage; the server re-encodes. |
| `GET /interests`, `GET /intents` | same, plus `GET /countries` | |

## As built in Phase 2

| Spec | Backend | Notes |
|---|---|---|
| `GET /intros/today` | same | `{date, items:[{id, rank, state, user (summary + bio), reason {type, label}, sharedInterests [{id, label}]}]}`. Made on first ask if the 06:00 job hasn't; people blocked, hidden or suspended since are left out at read time. |
| `POST /intros/:id/skip` | same | 30 days away. 404 for someone else's intro. |
| `POST /intros/:id/say-hi` | same | Opens or reuses the DM: `{conversationId}`. 403 `messages_closed` if they only take messages from people they follow. |
| `GET /search/users?q=` | same | ≥2 characters after a leading @; prefix match; ≤20; no blocked, suspended or deleted students. |
| `GET /places?category=` | same | `intake`, `club` (open only), `country`, `event` (ones you RSVP'd that started in the last 14 days). `{items:[{id, label, note, mine}]}`, your own first. |
| `GET /places/:id/people?cursor=` | same | 30 a page, `nextCursor`. Groups: discovery on only. Events: 403 unless you went and it's within 14 days. |
| `GET /me/qr-token` | same | `{token, payload, expiresAt}`. |
| `POST /qr/resolve {token}` | same | Token or full payload. `{user (summary + club), isMe, following}`; 404 `qr_expired` "This code has expired. Ask them to refresh it."; 403 `blocked`. |
| Jobs | `daily-intros` 06:00 Kigali, `qr-cleanup` hourly | |

## As built in Phase 3

| Spec | Backend | Notes |
|---|---|---|
| `GET /conversations?tab=&cursor=` | same | 30 a page. Rows: `{id, type, tab, title, user, group {id, kind, colour, memberCount, avatar}, lastMessage {id, type, createdAt, mine, preview}, unread, mentioned, favourite, archived, muted, requestSent, streak {weeks, status}, updatedAt}`. The app reads all four tabs and places each row with the same rule. |
| `GET /conversations/unread-summary` | same | `{favourites, chats, archived: false, groups, requests}`. Muted chats don't count. |
| (header) | `GET /conversations/:id` | One row, for a DM opened before its first message. |
| `PATCH /conversations/:id` | same | `{favourite?, archived?, muted?}`. |
| `GET /conversations/:id/messages?cursor=` | same, plus `after=` | Latest 50 oldest-first, `nextCursor` for older; `after` returns everything newer (polling). Also `typing: [userId]` and `request: {id, fromMe} | null`. |
| `POST /conversations/:id/messages` | same | `{clientId, type: text|photo|post_share, text?, mediaId?, postId?}`. Same clientId → the stored message. 403 `request_pending`, `request_declined`, `messages_closed`, `restricted`. |
| (delete) | `DELETE /conversations/:id/messages/:messageId` | Your own, or any as a group owner or moderator. |
| (read) | `POST /conversations/:id/read` | |
| (typing) | `POST /conversations/:id/typing` | Lasts 6 s. |
| `POST /conversations/dm {userId}` | same | `{conversationId, created}`. |
| `GET /requests` | same | `{items:[{id, conversationId, fromIntro, user (summary + bio), sharedContext {contexts, sharedInterests}, message {type, text, createdAt}, createdAt, expiresAt}]}`. |
| `POST /requests/:id/accept` / `delete` | same | Accept → `{conversationId}`. |
| `POST /groups {name, open, memberIds[]}` | same | 3–40 characters; 409 `name_taken` among open groups. Open → kind `club`, closed → `custom`. `{…group, invited}`. |
| `POST /groups/:id/join` | same | Used by Find's Clubs tab. |
| Realtime | socket.io at `/realtime` | `message.created`, `typing`, `conversation.updated`, `streak.updated` to `user:<id>` rooms. The app doesn't connect yet (no client package). |
| Jobs | `streaks-weekly` Monday 00:05 Kigali, `requests-expire` daily 03:00 Kigali | |

## As built in Phase 4

| Spec | Backend | Notes |
|---|---|---|
| `GET /feed?cursor=` | same | `{items, nextCursor, caughtUpIndex}`, 20 a page. Your people first, then everyone else; one cursor walks both. Leaves out blocked (either way), muted, suspended and deleted authors, hidden posts, held and removed posts. |
| `POST /posts` | same | `{text ≤300, intentId?, mediaId?, event? {title, startsAt, place}}` → `{post, status, reason}`. Event only with `going_to` / `event`. 403 `restricted`. |
| (one post) | `GET /posts/:id`, `DELETE /posts/:id` | Delete is the author's only. |
| `GET /users/:id/posts?tab=&cursor=` | same | `posts` \| `media` \| `likes` (yourself only, else 403). Your own held posts show on your Posts tab. |
| `POST/DELETE /posts/:id/like` | same | `{liked, likeCount}`; idempotent. |
| `POST/DELETE /posts/:id/hide` | same | For the Undo toast. |
| `POST /posts/:id/share` | same | `{key, conversationIds[], userIds[], note?}` → `{sent:[{conversationId, messageId}], failed:[{target, code, message}]}`. The key (8–64 of `A-Z a-z 0-9 _ -`) goes in the body rather than an `Idempotency-Key` header; each message's client id is `share:<key>:<target>`, so a retry sends nothing twice. Up to 20 targets. |
| (event) | `GET /events/:id`, `POST/DELETE /events/:id/rsvp` | RSVP → `{going, goingCount}`; idempotent. |
| Post view | — | `{id, author, text, intent {id, label}, photo {url, thumbUrl, width, height}, event {id, title, startsAt, place, goingCount, going}, likeCount, liked, mine, status, createdAt, commentCount, commentsOff}`. |
| (comments, Phase 8) | `GET /posts/:id/comments?cursor=` | `{items:[{id, author, text, createdAt, mine, canDelete}], nextCursor, commentCount, commentsOff}`, oldest first, 30 a page. Leaves out blocked (either way), suspended and deleted authors. |
| (comments, Phase 8) | `POST /posts/:id/comments` | `{text ≤500}` → the comment. 422 `nudge` when the bullying check flags it (not saved); 403 `comments_off`; 403 `restricted`. 30 an hour. |
| (comments, Phase 8) | `DELETE /posts/:id/comments/:commentId` | The comment's author or the post's author; 404 otherwise. |
| (comments, Phase 8) | `PATCH /posts/:id` | `{commentsOff}`, the post's author only. `POST /posts` also takes `commentsOff`. |
| (report) | `POST /reports` | New target `comment`; moderators can `remove_content` it. Notification type `comment` (`{postId, commenters[{id, firstName}], count}`), batched per post, never with the text. |

## As built in Phase 5

| Spec | Backend | Notes |
|---|---|---|
| (word list) | `GET /moderation/wordlist` | `{version, words[], phrases[]}`, already normalised. Signed in. |
| (nudge log) | `POST /moderation/nudges` | `{outcome: edited \| sent_for_review \| abandoned, source: device \| server}`; no text. 60/hour. |
| `POST /posts` | same | A flagged post answers 422 `{code: 'nudge', message}` unless `sendForReview: true`, which holds it (`status: held`, `reason: review`) and queues a `held_post` report. 10/hour. |
| `POST /reports` | same | `{targetType: post \| user \| message \| group \| compass_output, targetId, reason, aimedAt?, details?, block?, hideAuthor?}` → `{reportId, reviewWithinHours, blocked, hidden}`. 20/day (429 `too_many_reports`). Can't report your own things. |
| `GET /admin/reports?status=open\|closed&page=` | same | Moderators and admins (others 404). Sorted by priority, then reports on the same thing, then age. Rows carry a preview and the owner, never the reporter. |
| `GET /admin/reports/:id` | same | Opening sets `in_review` and starts the review clock. Includes related reports, active strikes and the owner's history. You can't open a report about yourself. |
| `POST /admin/reports/:id/actions` | same | `{action: approve \| remove_content \| warn \| restrict \| suspend \| escalate \| dismiss, durationDays?, note?}` → `{resolved, consequence}`. |
| (SLA dashboard) | `GET /admin/reports/stats` | Per priority: received, reviewed, within target, open, first-review median and p90, oldest open. |
| `POST /feedback` | same | `{type, text 3–1000, context?, screenshotMediaId?}` (screenshot must be your own private upload). 10/day. |
| `GET /me/feedback` | same | Your feedback with its status. |
| `GET /admin/feedback?type=&status=&page=` | same | Moderators see every type; admins see every type but Report, whose count still shows. |
| `PATCH /admin/feedback/:id` | same | `{status?, tags?, assignee?}`. Planned and Shipped notify the student once. |
| CSV export | `GET /admin/feedback.csv` | Cells that start with `= + - @` are defused. |
| `GET /me` | same | Now includes `role` (`student`, `moderator`, `admin`). |

## As built in Phase 6

| Spec | Backend | Notes |
|---|---|---|
| (header copy) | `GET /compass` | `{tagline, footer, perDay}`. |
| `POST /compass/messages` | same | `{text 1–1000, context?: {screen: compass \| create \| chat \| find, draft? ≤400, intentId?, otherUserId?}}` → `{reply: {id, capability, messages[], createdAt}}`. Blocks: `text {text}`, `people {people: [{user, why}]}`, `events {events: [{id, title, startsAt, place, goingCount, going, postId}]}`, `draft {text, intentId}`, `openers {openers[]}`, `support {contacts: [{label, value}]}`. 30 a day (429 `compass_limit`); 403 `compass_off`. Not streamed. |
| (openers) | `GET /compass/openers/:userId` | `{openers[]}`, up to 3; 404 if blocked either way. Not stored, not counted. |
| `GET /compass/history` | same | `{items: [{id, role: user \| assistant, content, createdAt}]}`, last 30 days, up to 100. |
| `DELETE /compass/history` | same | `{deleted}`. |
| Compass history purge (§8) | cron 03:00 Africa/Kigali | Deletes rows past `deleteAfter` (30 days). |
| `GET/PATCH /me` | same | `settings.compassOn` ("Use Compass"). |

## As built in Phase 7

| Spec | Backend | Notes |
|---|---|---|
| `/notifications` list | `GET /notifications?cursor=` | `{items: [{id, type, payload, read, createdAt}], nextCursor}`, newest first, 30 a page. Types: `new_follower`, `intro_accepted`, `message_request`, `mention`, `like`, `post_result`, `report_resolved`, `feedback_status`, `event_reminder`, `moderation_notice`, `moderation_alert` (`message` is push only). |
| unread dot | `GET /notifications/unread` | `{count}`. |
| mark read | `POST /notifications/:id/read`, `POST /notifications/read-all` | `{read}` / `{marked}`. The app marks all read when the list opens. |
| push tokens | `PUT /devices` `{token, platform: android \| ios}`, `DELETE /devices/:token` | A token moves to whoever signed in last on the device. Not called by the app yet (no push package). |
| settings per type, quiet hours | `PATCH /me` `{notificationPrefs: {types: {<type>: bool}, quietHours: {on, start, end}}}` | Read back in `GET /me` → `settings.notificationPrefs`. |
| `POST /analytics/events` (§8) | same | `{events: [{name, props?, at?}]}` up to 50 → `{accepted}`. 240 an hour. |
| Event reminders (§7) | cron every 15 min | Once per person and event, 1–2 hours before. |
| Moderation SLA alert (§7) | cron every 15 min | Once per priority report open > 4h. |
| Request expiry (§7) | cron hourly | Was daily. |
| (retention) | cron 03:30 Africa/Kigali | Deletes notifications older than 90 days. |

