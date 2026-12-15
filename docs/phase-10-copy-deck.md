# Phase 10 copy deck: The Network becomes Familiar

For approval before anything is built. Every string that changes, with what
it says now and what I propose, following
the rebrand brief (kept private). Strings not listed stay as they are.

Approved as proposed on 19 November 2026 ("build it all"). Rows marked
**New** add something that isn't on the screen today. Rows marked **Held**
wait for a separate answer (see "Held" at the end).

## 1. The name (every "The Network")

| Where | Now | Proposed |
|---|---|---|
| App title (`app.dart`) | The Network | Familiar |
| Splash | The Network | Familiar |
| Sign-in wordmark | The Network | Familiar |
| Sign-in footer | © 2026 The Network | © 2026 Familiar |
| Home title and its screen-reader label | The Network | Familiar |
| Wrong account (`validators.dart`) | The Network is for ALU students. Sign in with your @alustudent.com account. | Familiar is for ALU students. Sign in with your @alustudent.com account. |
| Sign-out confirm | You'll need to sign in again to use The Network. | You'll need to sign in again to use Familiar. |
| Feedback, "An idea" | What would make The Network better for you? | What would make Familiar better for you? |
| Bullying nudge | This could hurt someone. The Network has zero tolerance for bullying. … | This could hurt someone. Familiar has zero tolerance for bullying. … |
| Share profile | {name} on The Network | {name} on Familiar |
| QR, camera off | Camera access is off. Turn it on for The Network in your Settings. | **Held** with the icon name: iOS Settings lists the app by that name. |

**In the API too** (a `phase-10-rebrand` API branch):
- Wrong-account error (`auth.service.ts`).
- Bullying nudge (`posts.service.ts`).
- The push title for moderation and report updates (`push.ts`).
- The two "Thanks for keeping The Network kind." messages
  (`moderation-rules.ts`).

All become "Familiar".

**Held, needs your OK (platform folders):**
- **Name under the app icon:** `CFBundleDisplayName` and `CFBundleName` in
  `ios/Runner/Info.plist`, and `android:label` in `AndroidManifest.xml`.
- **iOS permission text:**
  - "The Network uses the camera to scan someone's code so you can add
    them."
  - "The Network uses your photos so you can add a profile picture or share
    a photo in a post or chat."

  Both become "Familiar …".

**Not in code, and each needs your OK:**
- **Store listing:** "Familiar: meet ALU students", with the subtitle
  "You've seen them around. Now say hi."
- **Google sign-in consent screen:** app name "Familiar". You change this in
  Google Cloud.
- **Share links:** `SHARE_LINK_BASE` still points at a placeholder
  (`thenetwork.example`). A real domain is your call.

## 2. Sign-in

| Where | Now | Proposed |
|---|---|---|
| Headline | Discover what matters most to you and connect effortlessly. | You've seen them around. Now say hi. |
| **New** line under it | (none) | Meet the students you keep crossing paths with, by name. |
| Card title | Sign in to continue | (keep) |
| Card line | Use your school Google account (@alustudent.com). | (keep) |
| Button | Sign in with Google | (keep) |

The visual sign-in and launch redesign you scrapped restarts after this deck,
using these words.

## 3. Onboarding

| Where | Now | Proposed |
|---|---|---|
| Interests, subtitle | Pick 3 or more. We use them to introduce you to people. | Pick 3 or more. We'll introduce you to students who share them. |
| Interests, empty tray | Nobody yet. You could be the first. | (keep) |
| Interests, button | Pick 3 to continue / Pick 2 more / Meet them | (keep) |

### New: "Where are you going this week?" (decision 3)

**Decided 19 November 2026: Going and join.** Picking an event is the
existing Going (RSVP). Picking a club joins it. Nothing changes until Done.
The step is shown once right after onboarding (no back button, with "Skip
for now"), and from People when there are no intros. The API gained
`GET /events/upcoming`, which lists events in the next 7 days that you may
see.

| Element | Built |
|---|---|
| Title | Where are you going this week? |
| Line | Pick any. After it happens, we'll introduce you to people who were there too. |
| "This week" note | People who go can see you went, for two weeks after. |
| Event chip | {title} · {weekday} |
| "Clubs" note | Joining a club adds you to its group chat. |
| Clubs you're already in | Shown picked; you leave a club from its group chat. |
| Buttons | Done; and, after onboarding only, Skip for now |
| Empty | Nothing on this week yet. / No open clubs yet. |
| Didn't save | Not saved. Check your connection and try again. |

## 4. Home

| Where | Now | Proposed |
|---|---|---|
| Meet today card | Meet today · Later · Say hi | (keep the words) |
| Meet today buttons | Later and Say hi the same width | **Canvas gap:** Say hi wider (1 : 1.5). Recommended: it's the action that counts. |
| Empty feed | Your feed fills up as you follow people and join groups. · Meet people | Posts from people you meet show up here. · Find someone |
| Divider | You're caught up with your people | (keep) |
| Divider | More from ALU | (keep) |

Layout (decision 2): Meet today stays first on Home and can't move below the
feed. That's already true; nothing to build.

## 5. People

| Where | Now | Proposed |
|---|---|---|
| Sparkle button | Shows a "Coming soon" toast | Remove until Compass is in People |
| No intros today | No intros yet today. Join your clubs and pick your interests so we can find people you have something in common with. · Find someone | No intros yet today. Tell us where you're going this week and we'll find people you cross paths with. · Where are you going? |
| After three | That's today's three. Three new people tomorrow. · Find someone | (keep) |
| Link under deck | Find someone you've seen around | (keep: it's the brand in one line) |

## 6. Find

No changes. "Where did you see them?" and "No one by that name. Try where you
saw them." already say the objective. The canvas's two-line no-results copy
stays one line, following the audit's one-line rule.

## 7. Add in person (QR)

| Where | Now | Proposed |
|---|---|---|
| Header on the result screen | Add someone | Add someone in person (same as the sheet) |
| **New** subtitle under "Scan their code" | (none) | Point your camera at their code. (canvas gap) |
| **New** subtitle under "Show my code" | (none) | Let them scan yours. (canvas gap) |
| My code hint | Turn up your screen brightness | Have them open Familiar and tap Scan their code. Turn up your screen brightness. (canvas gap) |
| Scan hint | Point at someone's code on their profile. Only students at your university can be added. | (keep) |

## 8. Chat

The open question from Phase 9: canvas wording or app wording, tab by tab.

| Tab | App now | Canvas | Proposed |
|---|---|---|---|
| Favourites | Favourite the chats you open most. Tap ••• on any chat and choose Favourite. | Favourite the people and groups you talk to most. They stay at the top here. | Favourite the people and groups you talk to most. Tap ••• on a chat to add them. |
| Chats | No chats yet. Say hi to someone from People, or open a profile and tap Message. · Meet people | No one-to-one chats yet. Say hi to someone from People. | No chats yet. Say hi to today's people, or find someone you've seen around. · Meet people |
| Archived | Archived chats rest here. Swipe a chat left to archive it. | Nothing archived. Archived chats stay quiet until someone mentions you. | (keep the app's: I can't confirm that archived chats come back on a mention, so I won't promise it) |
| Groups | Your class and country groups show up here, with any club you join. | No groups yet. | (keep the app's: it says where groups come from) |

The current Chats line is wrong today: profiles have a **Say hi** button, not
"Message".

## 9. Create

| Where | Now | Proposed |
|---|---|---|
| Text box, no tag picked | What's happening? | Looking for someone? Say it here. |
| Audience line | To everyone at ALU | (keep) |
| Layout | Full screen, Post in the header | **Canvas gap:** a raised card with your avatar beside the text. Recommended: **not now**. It's a layout change, not a message change. |

## 10. Profiles

| Where | Now | Proposed |
|---|---|---|
**Already there; nothing to build.** Others' profiles already show a
"what you share" card under the bio ("You were both at Debate night", "You
both like …"). The API sends it with the profile. I listed it as new by
mistake.

## 11. Notifications

| Type | Now | Proposed |
|---|---|---|
| Message request (in the app and in the push from the API) | {name} wants to send you a message. | {name} wants to say hi. |
| Intro accepted | {name} replied to your hi. | (keep: this is the moment we count) |
| Follow, like, comment, event, moderation | as now | (keep) |

## Held

1. ~~"Where are you going this week?"~~ Decided: Going and join (section 3).
2. **Name under the icon and the iOS permission text**, as listed under
   section 1.
