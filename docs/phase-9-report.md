# Phase 9 report: design audit fixes

Branch `phase-9-design-polish` (app) and `phase-9-photo-alt` (API). Both local, not pushed. Source: `design-audit-fixes.md` (16 November), items 1–25.

## Done when

| Check | State |
|---|---|
| Goldens updated | **Done.** Core widgets (Violet light/dark, Citrus light) and profile (3 states × Violet light, Violet dark, Berry light × text 1.0 and 2.0). |
| `flutter analyze` clean; all tests pass | **Done.** No issues; 859 app tests pass. API: 190 unit tests pass (see "Not verified"). |
| `grep -rn "AppSpacing\.\|showAppSnackBar\|PopupMenuButton\|FilledButton\|OutlinedButton\|AlertDialog" lib` finds only `lib/core/widgets/cg/` | **Done.** No matches outside `cg/`. The photo viewer is a plain `showDialog` with no `AlertDialog`. |
| Contrast checks for the switch, dots and field borders as unit tests | **Done.** `test/core/theme/tokens_test.dart`. |

## What changed, by audit item

| Item | Commit(s) | Note |
|---|---|---|
| 1. Avatar artifact | `943ee2f` | Not a rotation bug. The test renderer drew the avatar's soft shadow hard-edged. Goldens now draw real shadows. |
| 2. Venture card | `68a161a`, `53b8270` | Per F18: tilted tile, name, one-liner, stage pill, "Looking for". No duplicate "Venture". "Add a one-liner" opens the editor. |
| 3. Empty profile tabs | `68a161a` | Dashed `EmptyState` with the audit's copy. |
| 4. QR text on accent | `68a161a` | `onAccent` at full opacity; `muted` on the white card. |
| 5–7. Switch, dots, field borders | `2fb1b82` | New `field-line` token. The audit's hex values measured under 3:1, so the shipped values are #857F93 / #5E6AA2 (see decisions). |
| 8. Photo alt text | `4ebe9bc`, `8a65432`; API `43f48ec`, `aae43b4` | "Describe this photo" (≤120 characters) in Create and a new chat "Send photo" sheet. Cards, bubbles and the viewer label photos with it, or "Photo shared by {name}". The description gets the same bullying check as the post. |
| 9. Compass reply report | `2fb1b82` | ••• button (44×44, "More") and a custom semantics action. |
| 10. Hashtags | `2fb1b82` | Styled text only until hashtag search exists. |
| 11. Swipe deck | `2fb1b82` | "Card 1 of 3, …" announcement and skip / say-hi actions. |
| 12. One spacing scale | `2fa0e06`, `21e06c9` | `AppSpacing` is gone. Screen padding is 16. |
| 13. Material → `cg/` | `e1c764e` … `7893082` | Toasts, confirm sheets, `AppButton`, `AppSheet` menus, `ScreenHeader`, `RemovableChip`, `AppRow`. |
| 14. Hard-coded values | `68cc923` | Radii, text styles and durations come from tokens. |
| 15. Network screen | `99acd16` | Retired. The checklist opens Chat → Groups. |
| 16–21. Copy | `aca7a01`, `8cd8710`, `de42e36`, `1582a7c` | Sentence case, no university picker, specific buttons, one error pattern, "New here", "BSE · Year 2". |
| 22. "Asking" | `586ce0f` | The server catalog and mock already matched all 12 F4 names in spec order; only the chips golden still said "Question". It now reads the catalog. |
| 23. Profile spacing | `aa7fbb9` | 16 from stats to Links/More info, 12 to the tabs; the badge sits on the avatar's bottom edge. |
| 24. Empty states | `aa7fbb9` | Home, Find (no results, places, people), Search and Notifications now use the dashed card. Chat tabs, People and profile tabs already did. |
| 25. Screenshots and this report | this commit | 96 pictures below. |

Other fixes from this phase:

- **Golden failure images were tracked by mistake** (`fb203f3`). They're now ignored.
- **Report sheet overflowed at 200% text** (`42767a6`). The screenshots caught it; a widget test now guards it.
- **The post photo lost its screen-reader tap** after it was given a label. Fixed with a test, in `8a65432`.
- **Leftover "Couldn't…" load errors** in Find, People and the moderation screens now use the item-19 pattern. Find's search and place list gained Try again (`1582a7c`).

## Not verified

- **API database tests and migration.** The `*.db-spec.ts` suite wasn't run, and migration `20261116120000_media_alt` (adds `media.alt`) hasn't been applied to any database, because Docker wasn't running. None of the database tests check the photo's exact shape, so the new `alt` key shouldn't break them. Run `yarn test:db` before merging.
- **On a phone.** Nothing here was checked on a device. The iPhone still has the build from before the audit.
- **Deploy order.** The API rejects unknown fields (`forbidNonWhitelisted`), so a server without `phase-9-photo-alt` would refuse photos sent with a description. Deploy the API branch and its migration before this app build.
- **Chat's shared-post preview** carries no description yet: the API sends only the thumbnail URL there, so it falls back to "Photo shared by {name}".

## Screenshots against the canvas

### How they were made

`tool/screens/phase9_screens_test.dart`:

- runs the whole app (`TheNetworkApp`) on the mock backend, signed in as the demo student
- 390×844, with the bundled fonts and real shadows
- each screen in Violet light, Violet dark and Berry light, at text 1.0 and 2.0
- any layout error fails its shot, so every picture below rendered cleanly

It lives outside `test/`, so it isn't part of `flutter test`. The screens read the wall clock, so times drift and these are pictures, not regression checks. Regenerate with:

```bash
flutter test tool/screens/phase9_screens_test.dart --update-goldens
```

The profile pictures come from the profile goldens (`test/goldens/profile_golden_test.dart`) and show the top of the profile, as in Phase 8.

The canvas is "The Network — Design Directions", direction D. No board images are embedded here.

What the comparison covers:

- **Home, People and Create:** layout and copy, from each board's full source.
- **Other boards:** their copy, including templated text such as the per-tab empty states.

These are renders, not device captures.

### Home (D-Home)

- **Matches:** Matches: header with feedback and bell, the "Meet today" card with Later / Say hi, post cards (42px tilted avatar, `@handle · time`, intent badge, accent hashtags, 4:3 photo, like / reply / send / •••), floating nav with the raised + button.
- **Differs:** Canvas makes Say hi wider than Later (1 : 1.5); the app gives them equal widths. The canvas Reply action has a "Reply" label; the app shows the icon only. The mock has no real photos, so the photo is the `sunk` placeholder.

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/home_violet_light.png) | ![](phase-9-screens/home_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/home_violet_dark.png) | ![](phase-9-screens/home_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/home_berry_light.png) | ![](phase-9-screens/home_berry_light_x2.png) |

### People (D-People)

- **Matches:** Matches: title with the Compass sparkle, the "Find someone you've seen around" pill, the tilted card stack with the counter, "You were both at…", bio, "You both like" chips, Not today / Say hi.
- **Differs:** The mock seeds two intros, so the counter reads "1 of 2", not "1 of 3". The app adds a "Find someone instead" link under the deck.

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/people_violet_light.png) | ![](phase-9-screens/people_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/people_violet_dark.png) | ![](phase-9-screens/people_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/people_berry_light.png) | ![](phase-9-screens/people_berry_light_x2.png) |

### Find (D-Find)

- **Matches:** Matches: search by name or @username, "Where did you see them?" with Intakes / Clubs / Country / Events, chips per place.
- **Differs:** The canvas title is "Find someone"; the app shows the search field in the header instead. The canvas no-results copy is two lines ("No one by that name yet." + a hint); the app uses one line on the shared dashed card with Ask Compass (item 24).

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/find_violet_light.png) | ![](phase-9-screens/find_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/find_violet_dark.png) | ![](phase-9-screens/find_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/find_berry_light.png) | ![](phase-9-screens/find_berry_light_x2.png) |

### Chat · Favourites (D-Chats)

- **Matches:** Tab row, streak chip, ••• per row.
- **Differs:** the board's empty copy is "Favourite the people and groups you talk to most. They stay at the top here." The app says "Favourite the chats you open most. Tap ••• on any chat and choose Favourite." (not shown; the demo has a favourite).

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/chat_favourites_violet_light.png) | ![](phase-9-screens/chat_favourites_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/chat_favourites_violet_dark.png) | ![](phase-9-screens/chat_favourites_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/chat_favourites_berry_light.png) | ![](phase-9-screens/chat_favourites_berry_light_x2.png) |

### Chat · Chats (D-Chats)

- **Matches:** Message requests row with count, rows, "How streaks work" explainer.
- **Differs:** the board's empty copy is "No one-to-one chats yet. Say hi to someone from People." The app says "No chats yet. Say hi to someone from People, or open a profile and tap Message." with a Meet people button.

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/chat_chats_violet_light.png) | ![](phase-9-screens/chat_chats_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/chat_chats_violet_dark.png) | ![](phase-9-screens/chat_chats_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/chat_chats_berry_light.png) | ![](phase-9-screens/chat_chats_berry_light_x2.png) |

### Chat · Archived (D-Chats)

- **Matches:** The shared dashed empty card.
- **Differs:** the board's copy is "Nothing archived. Archived chats stay quiet until someone mentions you." The app says "Archived chats rest here. Swipe a chat left to archive it." I didn't switch, because I haven't checked that archived chats really come back on a mention.

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/chat_archived_violet_light.png) | ![](phase-9-screens/chat_archived_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/chat_archived_violet_dark.png) | ![](phase-9-screens/chat_archived_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/chat_archived_berry_light.png) | ![](phase-9-screens/chat_archived_berry_light_x2.png) |

### Chat · Groups (D-Chats)

- **Matches:** Create a group, country section ("you can be in one"), clubs.
- **Differs:** the board's empty copy is "No groups yet." The app explains where groups come from (not shown; the demo has groups).

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/chat_groups_violet_light.png) | ![](phase-9-screens/chat_groups_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/chat_groups_violet_dark.png) | ![](phase-9-screens/chat_groups_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/chat_groups_berry_light.png) | ![](phase-9-screens/chat_groups_berry_light_x2.png) |

### Create (D-Create)

- **Matches:** Matches: Cancel, "To everyone at ALU", the intent chip row (server list, "Asking" per F4), Help me write, Post.
- **Differs:** The canvas draws Create as a raised card with your avatar beside the text and "Say it to campus" as the lead when no tag is picked; the app is a full screen with Post in the header and "What's happening?" as the placeholder. The canvas line "Replies come to your chat, not a public thread." is now part of the Allow comments row, since posts have public comments (decision of 13 November).

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/create_violet_light.png) | ![](phase-9-screens/create_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/create_violet_dark.png) | ![](phase-9-screens/create_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/create_berry_light.png) | ![](phase-9-screens/create_berry_light_x2.png) |

### Report (D-Report)

- **Matches:** Copy matches the board word for word: "Report this post", "Post by @… They won't know who reported it.", the reasons with "Checked first", Next.
- **Differs:** **Fixed in this phase:** at 2.0 the sheet overflowed by 193px and "harassment" broke mid-word. Sheets now scroll, and the "Checked first" tag moves under the label at large text (`42767a6`).

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/report_violet_light.png) | ![](phase-9-screens/report_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/report_violet_dark.png) | ![](phase-9-screens/report_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/report_berry_light.png) | ![](phase-9-screens/report_berry_light_x2.png) |

### Feedback (D-Feedback)

- **Matches:** Matches: "Pilot", "Tell us how it's going", "We read every one.", the three types, "Attach screen and app version".
- **Differs:** —

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/feedback_violet_light.png) | ![](phase-9-screens/feedback_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/feedback_violet_dark.png) | ![](phase-9-screens/feedback_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/feedback_berry_light.png) | ![](phase-9-screens/feedback_berry_light_x2.png) |

### QR · sheet (D-QR)

- **Matches:** Matches: "Add someone in person", Scan their code, Show my code.
- **Differs:** The canvas adds a subtitle under each option ("Point your camera at a friend's code", "Let someone scan you"); the app shows the labels only. The shot is over your own (incomplete) profile.

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/qr_sheet_violet_light.png) | ![](phase-9-screens/qr_sheet_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/qr_sheet_violet_dark.png) | ![](phase-9-screens/qr_sheet_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/qr_sheet_berry_light.png) | ![](phase-9-screens/qr_sheet_berry_light_x2.png) |

### QR · My code (D-QR)

- **Matches:** Matches: the accent page, the tilted white card with avatar, name, handle and code, "Scan a code instead".
- **Differs:** The canvas also says "Have them open their profile and tap the code button."; the app only says "Turn up your screen brightness".

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/qr_my_code_violet_light.png) | ![](phase-9-screens/qr_my_code_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/qr_my_code_violet_dark.png) | ![](phase-9-screens/qr_my_code_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/qr_my_code_berry_light.png) | ![](phase-9-screens/qr_my_code_berry_light_x2.png) |

### QR · Scan (D-QR)

- **Matches:** Matches: "Scan a code", the privacy line, "Show my code instead".
- **Differs:** **Not a camera view.** The test has no camera, so this is the screen before the camera starts ("Use the camera"). The live viewfinder isn't shown.

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/qr_scan_violet_light.png) | ![](phase-9-screens/qr_scan_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/qr_scan_violet_dark.png) | ![](phase-9-screens/qr_scan_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/qr_scan_berry_light.png) | ![](phase-9-screens/qr_scan_berry_light_x2.png) |

### Profile: yours (D-Me)

- **Matches:** banner card, framed avatar slot, programme badge on the avatar's bottom edge, bio, interest chips, venture card, stats, Links / More info, Posts · Likes · Media, and the dashed "No posts yet" card.
- **Differs (demo data):**
  - The seeded student has no photo, so the dashed "+ Photo" slot shows instead of a face.
  - They are in Year 1, so the badge reads "BSE · Year 1".
  - Their only venture is from the older directory, "BuildLog", so the card shows "Add a one-liner" and no stage pill.
  - The board shows a photo, "Year 2", and a full F18 venture with "Building" and "Looking for".

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/profile_self_violet_light.png) | ![](phase-9-screens/profile_self_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/profile_self_violet_dark.png) | ![](phase-9-screens/profile_self_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/profile_self_berry_light.png) | ![](phase-9-screens/profile_self_berry_light_x2.png) |

### Profile: someone else's (D-Profile)

- **Matches:** back and ••• on the banner, badge, bio, Say hi, stats, Posts · Media.
- **Differs:** nothing structural. The board also pairs Say hi with a Follow button.

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/profile_other_violet_light.png) | ![](phase-9-screens/profile_other_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/profile_other_violet_dark.png) | ![](phase-9-screens/profile_other_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/profile_other_berry_light.png) | ![](phase-9-screens/profile_other_berry_light_x2.png) |

### Profile: empty (D-Me-Empty)

- **Matches:** "Pick a banner colour", the dashed "+ Photo" slot, "BSE · Year 1", the checklist, and the dashed "Write your first post" card.
- **Differs:** the board's empty card has a title ("No posts yet") over its line. The app follows the audit's one-line card: "No posts yet. Start with what you're working on or looking for."

| | 1.0 | 2.0 |
|---|---|---|
| Violet light | ![](phase-9-screens/profile_empty_violet_light.png) | ![](phase-9-screens/profile_empty_violet_light_x2.png) |
| Violet dark | ![](phase-9-screens/profile_empty_violet_dark.png) | ![](phase-9-screens/profile_empty_violet_dark_x2.png) |
| Berry light | ![](phase-9-screens/profile_empty_berry_light.png) | ![](phase-9-screens/profile_empty_berry_light_x2.png) |

## Open questions for you

- **Unused sections.** The Ventures, Clubs and Events sections are no longer reachable in the app, but I kept them. Deleting them would also remove their 13 tests. Should they go?
- **Small gaps against the canvas.** Should I close any of these? Each is a small change:
  - Create as a raised card with your avatar and "Say it to campus"
  - the QR option subtitles
  - the extra My code line
  - Say hi wider than Later on Home
- **Chat tab empty copy.** The spec says this copy is on the canvas, and the canvas copy differs from the app's on all four tabs (listed under each Chat screen above). Should I switch to the canvas wording?
