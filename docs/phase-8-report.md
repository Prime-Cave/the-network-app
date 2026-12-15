# Phase 8 report: Profile fidelity, comments and fixes

Branch `phase-8-profile-fidelity` (app) and `phase-8-comments` (API), each
with a PR into `staging`. Stacked on Phases 0–7.

## The design prompt: "make the profile match Common Ground"

| Check | State |
|---|---|
| Screenshots of your profile, someone else's and an empty one, in Violet light, Violet dark and Berry light, at text 1.0 and 2.0 | **Done**: 18 pictures below. These are renders from the golden-test harness (real widgets, real theme, the app's fonts), **not device captures**. They show the top of the profile (banner, details, tabs), not the post list under it. |
| Golden tests for the three states in light and dark | **Done**: `test/goldens/profile_golden_test.dart`, 18 goldens (3 states × 3 themes × 2 text sizes). |
| The avatar grep (`grep -rn "CircleAvatar\|UserAvatar" lib`) comes back empty | **Done**: no matches. `user_avatar.dart` is deleted; every avatar is a `TiltedAvatar`. |
| `flutter analyze` clean, all tests pass | **Done**: no issues; 803 app tests pass. API: 187 unit + 159 database tests pass. |

What changed on the profile (commit `887a93f`):

- **Banner**: a floating card 10 in from the edges, radius 30, 144 tall. It uses the person's colour with one soft circle, and its 44×44 icon buttons are white at 20%.
- **Avatar**: a 100px `TiltedAvatar` in a 5px frame. It drops in, or fades in under reduced motion.
- **Badge and details**: a programme badge ("BSE · Year 2") sits beside the avatar; country and intake move to More info.
- **Order**: name, handle, bio, shared context, interest chips, venture card, Say hi + Follow, stats, Links + More info, then the Posts · Likes · Media tabs.
- **••• sheet**: Report, Block and Share profile.
- **Empty profile**:
  - the banner is `accent-soft` with a "Pick a banner colour" button
  - a dashed "+ Photo" slot
  - the completion checklist
  - a dashed "Write your first post" card

Bugs the goldens caught and that are now fixed:

- Interest chips stretched to the full width at normal text size.
- "+ Photo" overflowed its slot at 2× text.
- "Following" broke mid-word at 2× text. Say hi and Follow now stack at large text sizes.

### Screens

Your profile:

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-8-screens/profile_self_violet_light.png) | ![](phase-8-screens/profile_self_violet_light_x2.png) |
| Violet dark | ![](phase-8-screens/profile_self_violet_dark.png) | ![](phase-8-screens/profile_self_violet_dark_x2.png) |
| Berry light | ![](phase-8-screens/profile_self_berry_light.png) | ![](phase-8-screens/profile_self_berry_light_x2.png) |

Someone else's profile:

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-8-screens/profile_other_violet_light.png) | ![](phase-8-screens/profile_other_violet_light_x2.png) |
| Violet dark | ![](phase-8-screens/profile_other_violet_dark.png) | ![](phase-8-screens/profile_other_violet_dark_x2.png) |
| Berry light | ![](phase-8-screens/profile_other_berry_light.png) | ![](phase-8-screens/profile_other_berry_light_x2.png) |

An empty profile:

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-8-screens/profile_empty_violet_light.png) | ![](phase-8-screens/profile_empty_violet_light_x2.png) |
| Violet dark | ![](phase-8-screens/profile_empty_violet_dark.png) | ![](phase-8-screens/profile_empty_violet_dark_x2.png) |
| Berry light | ![](phase-8-screens/profile_empty_berry_light.png) | ![](phase-8-screens/profile_empty_berry_light_x2.png) |

## Your additions

| Request | What was done | Test |
|---|---|---|
| Feedback button at the top right doesn't work | The screenshot step used a check that only works in debug builds. On phones (release builds) it threw, so the sheet never opened. The check is removed, and a failed screenshot no longer blocks the sheet. | `safety_sheets_test.dart` (regression test) |
| Nav bar too high | It now sits 12 above the home indicator (was the full safe area + 12), which gives screens about 30 more points. Sheets now open above the bar. | None; checked by eye in the simulator. |
| Anyone can create an event | Find → Events has "Create an event", which opens Create with Event chosen. The API already let any student post an Event. | `people_screens_test.dart` |
| Public comments under posts; the author can turn them off | See below. | `comments.db-spec.ts` (10), `push.spec.ts`, `comments_cubit_test.dart` (8), `home_screen_test.dart` (5), `create_screen_test.dart` |

How comments work:

- **On a post**:
  - Every post has a comment button and count, which opens a sheet of comments, oldest first, with a field to add one.
  - Reply still opens a private chat.
- **Moderation**:
  - Every comment runs the same bullying check as a post. A flagged comment is turned back with the nudge and not saved.
  - A comment can be deleted by its author or by the post's author.
  - It can be reported like a post, and moderators can remove it.
  - Comments from blocked, suspended or deleted accounts are hidden.
- **Turning comments off**: "Allow comments" in Create is on by default. The author can turn comments off or on again from the post's ••• menu. Existing comments stay readable.
- **Notifications**:
  - The post's author gets one notification per post, batched like likes ("Zara and 2 others commented on your post").
  - It never includes the comment's text.
  - It has its own switch in Settings → Notifications.
- **Checked in the iPhone simulator**:
  - I opened the comments on a post, typed a comment and sent it.
  - It appeared at the bottom and the count went from 2 to 3.
- **API**:
  - `GET`/`POST /posts/:id/comments` and `DELETE /posts/:id/comments/:commentId`
  - `PATCH /posts/:id {commentsOff}`
  - migration `20261113130000_post_comments`

## Pending your confirmation

Nine new items are under "Phase 8" in `decisions.md`. They are:

- comments at all, and on by default
- the nudge for flagged comments (rather than holding them for review)
- the comment notification opens your profile
- the nav bar gap
- where the Create event button sits
- the banner colour picker
- links copy to the clipboard (opening them needs `url_launcher`, a new package that needs your OK)

## Not done

- Device screenshots at 2× text. Use the goldens above, or I can take simulator captures of each state if you want them.
- Profile links copy rather than open, because opening them needs `url_launcher`.
