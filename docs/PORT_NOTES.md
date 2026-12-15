# Port notes

What was carried over from the original prototype, what was fixed, what was
decided, and what had to be inferred.

**Important caveat.** This code was written without access to a Flutter or
Dart SDK, so it has not been compiled or run. Run `flutter pub get`,
`flutter analyze` and `flutter test` before relying on it, and expect a small
number of compile or lint fixes.

## Source

The brief described a web app, but the only codebase supplied was a Flutter
UI prototype called "The Network": static screens, hard-coded data, no
backend. With the owner's agreement that prototype was treated as the spec.

## Features ported

| Feature | Notes |
|---|---|
| Splash | Shown while the session is checked; the router moves on. |
| Sign-in with Google | The only sign-in method (see "Decisions from the owner"). ALU accounts only. |
| Username | Assigned from the email at sign-up; changeable in Edit profile with a live availability check. |
| Onboarding 1: personal details | Name, university, programme, intake, country (searchable) and bio, with validation. |
| Onboarding 2: interests and skills | Same lists as the prototype; at least one required. |
| Onboarding 3 and 4: venture | "Do you run a venture, NGO or business?" Yes opens the venture form (step 4 of 4); No finishes. The venture is created with the profile in one call, so a rejected submission leaves nothing half-saved. Built after the port. |
| Profile | Banner, avatar, bio, country, intake, links, ventures, follower counts, Posts / Likes / Media tabs. |
| Other students' profiles | Same screen with Message and Follow buttons, opened from search, posts, ventures and chats. |
| Post card | Hashtag highlighting, like, comment count, bookmark, "liked by". |
| Edit profile | Username, name, university, programme, intake, country, bio, links. Changing country moves the student to that country's group. |
| More info | University, programme, intake, country, location, date joined, username changes. |
| Settings | Notifications preference, working dark mode, log out. |
| Notifications | Follow and tag notifications, grouped by day, paged with "View More". |
| Search | Search by name or username; recent searches with remove and clear all. |
| Bottom navigation | One shared bar; each tab keeps its state. |
| Home feed | Your posts and posts by people you follow, newest first. Pull to refresh; the next page loads near the end. Following or unfollowing someone updates it straight away. Tap an author to open their profile. Built after the port. |
| Post media | Instagram rules: full width, each post's own shape clamped between 4:5 portrait and 1.91:1 landscape, square by default. |
| Chat | The landing tab. Direct conversations and Groups in two sections with unread badges. Messages appear at once as "Sending…" and stay marked "Not sent" with Send again / Delete if the send fails. "Message" on a profile opens or starts the conversation. |
| Country groups | One group per country. Membership comes from the country on each profile, so onboarding joins the group and changing country moves the student. |
| Network (Ventures) | Directory of student ventures, NGOs and businesses: search, filter by kind, venture page with copyable contacts and the founder, and "Add your venture". |
| Network (Clubs) | Any student can start a club and becomes its admin. Public clubs are joined at once; private clubs take a request an admin approves or declines. Members see announcements, which admins post. Every club has a group chat in Chat. Built after the port. |
| Network (Events) | Any student can host an event. "I'm going" with an optional capacity ("Full" when reached), comments, and the host can cancel it for everyone. Filters: Upcoming, Going, Hosting, Past. Built after the port. |

## Not ported, and why

| Item | Reason |
|---|---|
| "Click to change image" | It was a TODO in the prototype. Photos need storage and an image-picker plugin. The chip was removed so the UI does not offer something it cannot do; avatars show the user's initial. |
| "En" label on sign-in | A static label that looked like a language switcher. The app has no translations, so it was removed. |
| Post overflow menu (three dots) | An icon with no menu behind it and no hint of what it should contain. |
| Blocked Accounts, Privacy & Safety, Contact Us | Rows with empty handlers and no screens. Kept in Settings, shown disabled with a "Soon" tag. |
| Comments | The count is shown; there was never a comments screen. |
| Tapping a notification | Rows were not tappable in the prototype, and two of the three types point at screens that do not exist (a post, a conversation). |

## Bugs fixed

Each entry: what was wrong, why, and what the rebuild does.

1. **App opened on onboarding step 3.**
   The `/` route pointed at the interests screen, a shortcut left in from
   development, so splash and sign-up were unreachable.
   *Fix:* the app starts on splash and one redirect function sends each user
   to the right place for their auth state. Covered by `redirect_test.dart`.

2. **Sign-up and onboarding were dead ends.**
   Every Continue button had an empty handler and no Home route existed.
   *Fix:* the whole flow is wired: sign-in sets the session, onboarding
   collects answers across its steps and submits once, and the router
   leaves onboarding when the profile is marked complete.

3. **"Username is not available" showed before anything was typed.**
   The availability flag was initialised to `false`, then set to "unknown"
   on the first keystroke and never evaluated again. No check existed.
   *Fix:* the username step was later removed from onboarding at the owner's
   request, and the check now lives on the username field in Edit profile. It
   starts neutral, validates each edit locally, checks the backend after a
   short debounce, ignores stale responses and offers a retry if the check
   fails. Save is enabled only for the existing username or an available new
   one.

4. **Edit profile silently dropped a link.**
   There were two link inputs and the first one's controller was never read.
   *Fix:* one input with an Add button. Links are validated and normalised,
   duplicates are rejected, and anything still in the input when Save is
   pressed is added first, or blocks the save with an error if it is invalid.

5. **Removing a link could remove the wrong one.**
   Links were removed by value, which deletes the first match when the same
   link appears twice.
   *Fix:* removal is by position, and duplicates can no longer be added.

6. **Edit profile "Save" saved nothing.**
   The handler only closed the screen.
   *Fix:* it saves through the repository, shows progress, reports failure,
   and the profile screen and tab-bar avatar update from the change.

7. **Search tab showed a chat icon; its Home icon opened Profile.**
   Copy-paste errors in a navigation bar that was duplicated per screen.
   *Fix:* one shared navigation bar with the correct icons and destinations.
   Covered by `app_bottom_nav_test.dart`.

8. **Tab state and back behaviour were inconsistent.**
   Each screen built its own bar (two different heights, separate
   selected-index state, a mix of `push` and `go`), so "selecting" most tabs
   only recoloured an icon.
   *Fix:* a `StatefulShellRoute` with one bar. Each tab keeps its own stack.

9. **Profile avatar did not overlap the banner.**
   The offset arithmetic came out at 0.45 px. An avatar in a later sliver
   also paints underneath a pinned app bar, so the approach could not work.
   *Fix:* the banner and avatar are one widget and the avatar overlaps by a
   fixed share of its height.

10. **Personal-details fields were invisible.**
    White inputs on a white background.
    *Fix:* all inputs share one filled style from the theme.

11. **Avatar on personal details was not a circle and always showed "E".**
    A "circle" drawn in a 156 by 130 box with a hard-coded initial.
    *Fix:* one avatar widget; it previews the first initial as you type.

12. **Dark Mode defaulted to on and did nothing.**
    The app only had a light theme.
    *Fix:* a real dark theme, defaulting to off, applied app-wide.

13. **Notifications toggle showed a "notifications off" icon while on.**
    *Fix:* the icon follows the setting.

14. **Notifications were listed under the wrong day.**
    Section names and items were hard-coded separately, so items stamped
    "3 days ago" sat under "Yesterday" and an empty "Last 7 days" header was
    still drawn.
    *Fix:* sections are computed from each timestamp by calendar day, and
    empty sections are not shown. Covered by
    `notification_presentation_test.dart`.

15. **Unread highlighting ignored the read flag.**
    The tint was tied to the notification's type, and `isRead` was unused.
    *Fix:* unread items are tinted, whatever their type.

16. **Search did nothing.**
    The text field was not connected to anything.
    *Fix:* debounced search with loading, empty and error states.

17. **No input was validated.**
    *Fix:* shared validators for school email, username, names, bio and
    links, used by the forms and again by the mock backend.

18. **Sample data contradicted itself.**
    Five spellings of one username, a profile whose edit form showed a
    different person's name, and university and programme lists that differed
    between onboarding and edit profile (onboarding did not include ALU).
    *Fix:* one seeded dataset and one university list used everywhere.

19. **Copy slips.** The sign-in tagline ended in a comma and the footer used
    "@2025" for a copyright line.
    *Fix:* the tagline is a complete sentence and the footer shows the
    current year with a copyright sign.

20. **Stale test.** The single test referred to a timer and a painted logo
    the splash screen never had.
    *Fix:* replaced by tests of real logic.

## Design flaws addressed

- **Theme bypassed.** Screens defined their own text helpers and near-duplicate
  hex colours, and font sizes were borrowed from spacing constants (leaving
  one style at 8 px). Now every colour and text style comes from the theme,
  spacing and type are separate scales, and `google_fonts` is referenced in
  one file.
- **Accessibility.** 25 to 30 px `GestureDetector` targets with no semantics
  were replaced with Material buttons and ink wells, tooltips and semantic
  labels, and a live region for the username check.
- **Deprecated APIs** (`withOpacity`, `Switch.activeColor`) removed.
- **Repo hygiene.** A `.gitignore` is included: `build/`, `ios/Pods`, Flutter
  `ephemeral` folders and `android/local.properties` should not be committed.
  The bundle identifier is still `com.example...` and should be changed
  before release.

## Design decisions

| Decision | Reasoning |
|---|---|
| Feature-first folders, with domain / data / presentation inside each | Keeps a feature's code together while still separating UI from data access. |
| Cubits (`flutter_bloc`) | Explicit state objects, logic testable without widgets, small and stable API. Full Blocs with events would add ceremony this app does not need. |
| Repository interfaces with one shared in-memory backend | The app runs today, and a real backend replaces the mock classes without touching the UI. |
| Repository update streams | Keeps profiles and posts consistent across screens without screens referencing each other. |
| Router-driven auth flow | One tested function owns "who may be where"; screens never navigate on sign-in or sign-out. |
| `StatefulShellRoute` for tabs | Each tab keeps its stack and scroll position. |
| Onboarding on a single route | The step is state in one cubit, so system back, the back button and restoring typed values all work the same way. |
| Optimistic updates with rollback | Follow, like and bookmark feel instant, and failures are still reported. |
| Custom bottom bar, not Material's `NavigationBar` | Preserves the prototype's look (filled square for the active tab, avatar for Profile). |
| Bottom-sheet pickers for university and programme | Larger touch targets than a dropdown, and the same control on both forms. |
| Profile tabs switch content inside one scroll view | Simpler and more robust than nested scroll views; the cost is no swipe between tabs. |
| No persistence yet | With a mock backend there is nothing durable to restore. Session and settings persistence belong with the real backend. |
| Packages kept to five | `flutter_bloc`, `equatable`, `go_router`, `flutter_svg`, `google_fonts`. No code generation. |

## Decisions from the owner

Confirmed after the first review, and applied to the code.

1. **Email domain.** `@alustudent.com` only.
2. **Programmes.** BSE, BEL and IBT. Shown as "BSc. Software Engineering
   (BSE)", "Bachelor of Entrepreneurial Leadership (BEL)" and "International
   Business and Trade (IBT)".
3. **Sign-in is Google only.** The email field and Continue button were
   removed; the screen has one "Sign in with Google" button. Real Google
   sign-in needs a backend, so for now the button opens a clearly labelled
   stand-in chooser (`lib/app/mock_google_account_picker.dart`) offering the
   demo account or any `@alustudent.com` address.
4. **Usernames come from the email.** `a.student@alustudent.com` becomes
   `a.student`. The username step was removed from onboarding, which is now
   two steps, and the first step tells the student their username.
5. **Usernames can be changed** from Edit profile. Each change is counted and
   dated, which is what "More info" displays.
6. **The app lands on Chat**, like Snapchat (changed from Home). The app
   should feel like Snapchat, X and Instagram combined.
7. **Chat has Direct and Groups sections; the Network tab holds Ventures,
   Clubs and Events.** Students are placed in their country's group automatically.
8. **Onboarding asks for intake, country and whether the student runs a
   venture**, matching the ALU-Globe backend. The venture form matches the
   backend's fields: name, kind, category and description are required;
   mission, location, website, email, phone, year established and social
   links are optional.
9. **Post media follows Instagram's shapes** (see "Features ported").

Three consequences of those decisions that were not spelled out:

- **Dots are now allowed in usernames**, because email-derived names contain
  them. A dot cannot start or end a username or follow another dot.
- **Email names that break the rules are adjusted**: other characters become
  underscores, names over 20 characters are cut, names under 3 are padded
  with underscores, and a clash gets a number ("name2").
- **There is no limit on username changes.** Say if there should be one.

## Inferred, please confirm

These were not stated anywhere and were reasonable guesses.

1. **Programme names.** The full names for BSE, BEL and IBT above are my
   expansion of the abbreviations.
2. **Limits.** Usernames 3 to 20 characters, bio 160 characters, 5 links, 10
   recent searches. All in `app_config.dart`.
3. **Viewing and following other students.** The prototype had an unused
   `FollowButton`, follower counts and follow notifications, so search
   results open a profile with a follow button.
4. **Likes and Media tabs.** Placeholders in the prototype. Likes shows posts
   the user liked; Media shows the user's posts that have an image.
5. **Like and bookmark are tappable.** They were display-only pills.
6. **Links chip.** Opens a sheet listing the links; tapping one copies it.
    Opening a browser needs the `url_launcher` plugin.
7. **Notifications are marked read when the list is opened.**
8. **"Account Location"** defaults to the university's location.
9. **Follow notification wording** changed from "a, b, 3+ followed you" to
    "a, b and 3 others followed you".
10. **What the Home feed contains.** Your own posts and posts by people you
    follow, newest first, with nothing ranked or suggested. Pages of 10
    (`AppConfig.feedPageSize`). An empty feed offers "Find people", which
    opens Search.
11. **Intakes.** January, May and September, from 2018 up to the last intake
    that starts within a year (admitted students can join early). Stored as
    "2025-09". Per university in `university.dart`.
12. **Venture categories.** The backend's list was not available, so the 13
    sectors in `VentureCategories.all` are my choice.
13. **Venture kinds.** Venture, NGO, Business, Other.
14. **Country list.** Mirrors the backend's enum using ISO codes; Kosovo is
    "XK".
15. **Groups show every student from that country** at the university, with
    no admins or moderation yet.
16. **Direct chats appear in the list only after the first message**, so
    opening "Message" and leaving creates nothing visible.
17. **Failed messages are kept, not rolled back.** They stay in the thread
    marked "Not sent" with Send again and Delete, as messaging apps do,
    rather than vanishing.
18. **Chat loads every message in a conversation at once.** Fine for seeded
    data; a real backend needs paging of older messages.
19. **Contacts on a venture page are copied on tap**, like profile links,
    because opening mail, phone or a browser needs `url_launcher`.
20. **Club categories.** The 10 in `ClubCategories.all` are my choice.
21. **The last admin can't leave a club**, so no club is left without one.
    There is no way yet to make another member an admin.
22. **Club names are unique, ignoring case.**
23. **Events are not linked to clubs.** The backend's event has no club id.
24. **All events are public.** The backend's PUBLIC/PRIVATE visibility is
    not built.
25. **An event with no end time lasts 2 hours** for working out whether it
    is happening now or has ended (`AppConfig.eventDefaultLength`).
26. **The host is not counted as an attendee** and cannot press "I'm going".
27. **Comments stay open on cancelled and past events.** There are no
    replies, and comments cannot be deleted.
28. **Joining a club and "I'm going" are optimistic** and undone with a
    message if they fail. Cancelling an event asks first and waits for the
    server, because it affects everyone.
29. **After starting a club or creating an event, its page opens.**
30. **Announcements are written in a bottom sheet** on the club page.
