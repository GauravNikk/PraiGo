# PRAiGO — Join a Hangout

A clean, spontaneous campus hangout app built in **Flutter + Riverpod**. Students can discover hangouts happening in the next few hours, start a new one in seconds, and join or leave with instant capacity updates.

> Replace this line with your optional demo GIF / short screen recording link before submitting.

---

## Quick Start (Zero Setup — Mock + Local Storage)

The app runs immediately out of the box using realistic campus seed data persisted locally via `shared_preferences`. No API keys required.

```bash
# 1. Install dependencies
flutter pub get

# 2. Run static analysis
flutter analyze

# 3. Run unit & controller tests
flutter test

# 4. Launch the app
flutter run
```

### Running with Supabase (Auth, Profiles, Avatars & Live Hangouts)
1. Run `supabase/schema.sql` in the SQL Editor (creates `hangouts`, `hangout_attendees`, `profiles`, the public `avatars` Storage bucket, RLS policies, explicit `GRANT`s, and atomic `join_hangout`, `leave_hangout`, and `create_hangout_with_host` RPCs).
2. In Supabase Dashboard → **Authentication → Sign In / Providers → Email**, make sure **Email** is enabled. *(For instant sign-in + avatar upload right after registering while testing, disable **Confirm email**.)*
3. Copy `dart_defines.example.json` to `dart_defines.local.json` (already in `.gitignore`) and fill in your Project URL and publishable/anon key. Never commit keys or database passwords.
4. Launch from:
   - **Terminal:**
     ```bash
     flutter run --dart-define-from-file=dart_defines.local.json
     ```
   - **VS Code:** Pick **`PRAiGO (Supabase)`** in `.vscode/launch.json` and press F5.
   - **Android Studio / IntelliJ:** Run `main.dart` (`.idea/runConfigurations/main_dart.xml` already passes `--dart-define-from-file=dart_defines.local.json`).

> **Note:** Hot reload / hot restart will not pick up new `--dart-define` values — fully stop and re-run the app after editing `dart_defines.local.json`.

---

## What's Inside

- **Splash, Onboarding & Auth (Supabase):** Theme-matched kinetic splash screen with image precaching, full-bleed parallax onboarding, and Supabase email/password Login & Register with profile photo upload (`image_picker` → Storage `avatars` bucket) plus account avatar/logout menu on the feed.
- **Upcoming Hangouts Feed:** Shows hangouts happening in the next few hours with title, campus location, start time (`in 18m` + formatted time), vector icon bubble category pill, thumbnail photo, and live spots-left indicator.
- **Create a Hangout:** Fast bottom-to-top flow with title, campus location presets, quick start-time chips (`+15m`, `+30m`, `+1h`, `+2h`, custom), and max people stepper (`2–20`). Host automatically fills the first spot.
- **Instant Join & Leave:** Optimistic Riverpod state updates spots left immediately with haptic feedback, prevents double-taps and double-joining, disables joining once full, and rolls back gracefully if persistence fails.
- **Clean Architecture:** Strict `presentation -> domain <- data` separation so pure Dart join/leave rules are fast to test and the repository swaps cleanly between local storage and Supabase.
- **Polished Mobile UI:** Light & dark themes inspired by Partiful, Luma, and Linear Mobile, auto-generated skeleton loaders (`shimmer_ui`), `go_router` navigation, and responsive clamped layouts (`flutter_screenutil` + `ConstrainedBox`).

---

## Tech Stack

- **Flutter / Dart 3** (Material 3)
- **Riverpod** (`flutter_riverpod`) for state management & optimistic updates
- **go_router** for declarative navigation
- **shimmer** for skeleton loading states
- **flutter_screenutil** + `LayoutBuilder` constraints for responsive sizing
- **shared_preferences** for local persistence (default)
- **supabase_flutter** (Auth, Postgres RPCs, Storage `avatars`)
- **image_picker** for profile photo selection (Android, iOS, Web)
- **flutter_test** + **mocktail** for unit & controller tests

---

## Product Note (<= 1 Page)

### 1. Who this first screen is for — and what I left out on purpose
This first screen is built for **bored or free-window college students on the same campus** who have 20–90 minutes to kill between classes, labs, or hostel evenings and want an effortless *"who's down right now?"* answer. The feed prioritizes immediacy over browsing: **title, place, start time, and spots left** are scannable in under 2 seconds, and joining takes a single tap.

**What I left out on purpose:**
- **Group chat & DMs:** Adds moderation, notification noise, and stalls spontaneous decisions; a clean place + start time is enough to get people out the door for an MVP.
- **Complex social graphs, profiles & followers:** Unnecessary friction on day one before proving core supply/demand on a single campus.
- **Maps & live GPS tracking:** Battery-heavy, privacy-sensitive, and slower to trust than familiar campus landmarks (e.g., *Nescafe*, *Library Lawns*, *Basketball Court*).
- **Recurring/future-week event planning:** Keeps the feed strictly focused on spontaneous *next-few-hours* hangouts so it never feels like a dead bulletin board.

### 2. One number I'd watch in Week 1 — and why
**`% of created hangouts that reach >= 1 non-host join within 30 minutes of posting` (Fill / Activation Rate).**

Downloads or raw hangout posts can be vanity metrics. For a spontaneous campus product, the magic moment is **liquidity**: if a student bravely posts *"Chai at Nescafe in 20 min"* and nobody joins, they won't post again. Conversely, if even half of posted hangouts attract a real classmate quickly, both hosts and joiners build trust in the loop and return organically the next day.

### 3. Biggest risk — and one change that would reduce it
**Biggest risk: No-shows (and awkward safety/trust anxiety for first-time joiners).**  
If 3 people tap Join on a 4-person hangout and only 1 shows up, the host feels embarrassed and churns permanently.

**One change to reduce it:**  
Add a lightweight **1-tap "Leaving now / On my way" check-in nudge 15 minutes before start time** (plus `.edu` / college email domain verification for host/attendee trust). If a joined student doesn't confirm or taps *"Can't make it"*, their spot is automatically released back to the feed so waitlisted or late-browsing students can fill it — protecting both turnout and social trust.

---

## Testing Strategy

Run all tests with:
```bash
flutter test
```

Tests verify:
- Auth rules validate name, email, and password.
- Joining an open hangout decrements `spotsLeft` by 1 and adds the user.
- Joining a full hangout returns `HangoutFullFailure` and leaves state unchanged.
- Double-joining by the same user returns `AlreadyJoinedFailure`.
- Leaving a joined hangout increments `spotsLeft` by 1.
- Leaving when not joined returns `NotJoinedFailure`.
- Creating a hangout validates title/place/time/capacity and auto-joins the host.
- `HangoutsController` performs optimistic state updates and rolls back cleanly if the repository throws.

---

## Future Upgrades Roadmap (Post Take-Home)

When moving from MVP take-home to a production campus launch, the architecture supports dropping these in cleanly:

1. **Real-Time Sync & Presence (Supabase Realtime):** Live stream updates when someone joins/leaves across devices, eliminating manual refresh.
2. **Campus Email Verification & Trust Badges:** Restrict visibility by `.edu` / verified college domain to solve student safety and reduce spam.
3. **15-Minute "On My Way" Check-In + Waitlist Auto-Fill:** Push notification (`FCM`) that releases ghosted spots automatically to reduce no-shows.
4. **Scoped Ephemeral Hangout Chat:** Lightweight room chat that unlocks only after joining and auto-archives 2 hours after the hangout ends.
5. **Quick Repeat & Smart Templates:** One-tap *"Host my usual 5 PM chai run"* based on past hangouts.
6. **Observability & Analytics:** Firebase Crashlytics + PostHog events (`hangout_created`, `hangout_joined`, `hangout_full_viewed`, `hangout_left`).
7. **Safety Controls:** One-tap report/block, host kick/cancel hangout with instant attendee notification, and public campus-spot guidelines.
8. **Design Polish:** Hero transitions between feed card and detail screen, animated slot-machine counter flip on `spotsLeft`, and tablet/web split-pane layout.

---

## Architecture & Docs

For full engineering specifications, see:
- `PROJECT.md` — Master spec, Gen-Z UI design system tokens, AI-agent rules
- `STRUCTURE.md` — Clean Architecture tree, Riverpod graph, `go_router`, Supabase SQL schema
- `APP_FLOW.md` — User journeys, optimistic update state flows, error/empty state handling
