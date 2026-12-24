# PRAiGO — Join a Hangout

Spontaneous campus hangouts app built with **Flutter** and **Riverpod**. Students can see what's happening in the next few hours, post a hangout quickly, and join or leave with immediate spot updates.

## Running the App

Default mode uses seed data stored locally via `shared_preferences` — no backend keys needed.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### Running with Supabase (Auth, Profiles, Avatars & Live Hangouts)

1. Run [`supabase/schema.sql`](supabase/schema.sql) in the Supabase SQL Editor (creates `hangouts`, `hangout_attendees`, `profiles`, the public `avatars` Storage bucket, RLS policies, explicit `GRANT`s, and atomic `join_hangout` / `leave_hangout` / `create_hangout_with_host` RPCs).
2. In Supabase Dashboard → **Authentication → Sign In / Providers → Email**, make sure **Email** is enabled. *(For instant sign-in + avatar upload right after registering while testing, disable **Confirm email**.)*
3. Copy [`dart_defines.example.json`](dart_defines.example.json) to `dart_defines.local.json` (already in `.gitignore`) and fill in your Project URL and publishable/anon key. Never commit keys or database passwords.
4. Launch from:
   - **Terminal:**
     ```bash
     flutter run --dart-define-from-file=dart_defines.local.json
     ```
   - **VS Code:** Pick **`PRAiGO (Supabase)`** in `.vscode/launch.json` and press F5.
   - **Android Studio / IntelliJ:** Run `main.dart` (`.idea/runConfigurations/main_dart.xml` already passes `--dart-define-from-file=dart_defines.local.json`).

> **Note:** Hot reload / hot restart won't pick up new `--dart-define` values — fully stop and re-run the app after editing `dart_defines.local.json`.

## Layout

```text
lib/
├── core/        # env flags, media URLs, constants, failures, Result, theme, router, time formatting
└── features/
    ├── auth/
    │   ├── domain/        # UserProfile entity, AuthRepository contract, AuthRules
    │   ├── data/          # SupabaseAuthRepository (Auth + Storage avatars)
    │   └── presentation/  # AuthController, Splash, Onboarding, Login, Register
    └── hangouts/
        ├── domain/        # Hangout entity, HangoutRepository contract, pure HangoutRules
        ├── data/          # DTO, seed data, SharedPreferences source, local & Supabase repos
        └── presentation/  # Riverpod providers/controller, Feed, Create, Detail, shared widgets
```

Dependencies point inward (`presentation -> domain <- data`), so join/leave/validation logic is pure Dart with no Flutter imports.

## Screens & Flows

- **`/splash` (`SplashScreen`)**: Theme-matched animated wordmark reveal that checks the Supabase session and precaches onboarding/auth images in parallel.
- **`/onboarding` (`OnboardingScreen`)**: Full-bleed edge-to-edge swipeable intro with bottom gradient fade, parallax photography, story progress bars, and frosted Skip pill (shown on fresh launch when signed out).
- **`/login` (`LoginScreen`) & `/register` (`RegisterScreen`)**: Supabase email/password authentication (`4–8` character password rule), visibility toggle, `Forgot password?` popup (notes reset is not yet enabled in this build), and profile photo upload (`image_picker` → Supabase Storage `avatars` bucket).
- **`/history` (`HistoryScreen`)**: Role-based previous & participated plans list (`Main Admin` sees all campus plans; students/hosts see plans they hosted or joined), with `Run again`, `Recap`, and `Delete` actions.
- **`/profile` (`ProfileScreen`) & `/users/:id` (`UserProfileScreen`)**: Edit own name/photo, logout confirmation, view hosted/joined counts, and browse masked profiles (`ga***@test.in`) for other members.
- **`/` (`FeedScreen`)**: Upcoming hangouts sorted soonest-first, shimmer loading cards, category vector icon bubbles + photo thumbnails, filter pills (`All`, `Next 1 hr`, `Joined`), avatar + logout menu, pull-to-refresh, empty/error states.
- **`/hangouts/new` (`CreateHangoutScreen`)**: Title, category vibe, location presets, quick start-time pills (`+15m`, `+30m`, `+1h`, `+2h`, custom picker), and max-people stepper (`2–20`). Host automatically fills the first spot.
- **`/hangouts/:id` (`HangoutDetailScreen`)**: Attendees list, host badge, capacity progress bar, and sticky Join/Leave/Full action with fallback UI for missing IDs.
- **Optimistic updates**: Joining/leaving updates the UI immediately, locks duplicate taps while in flight (`pendingActionIdsProvider`), disables joining when full (while still letting attendees leave), and rolls back if the repository fails or throws.

## Product Note

### Who this first screen is for — and what I left out
This screen is for college students with a free 20–90 minute window between classes, labs, or hostel evenings who want to know *"who's doing something right now?"*. Everything stays scannable in a couple of seconds: title, place, start time, and spots left.

Left out on purpose:
- **Chat / DMs**: adds moderation and noise before proving the basic join loop.
- **Profiles / followers**: unnecessary friction on day one.
- **Live maps / GPS**: heavier on battery/privacy than familiar campus landmarks (Nescafe, Library Lawns, Basketball Court).
- **Next-week recurring events**: keeps the feed strictly about the next few hours so it doesn't feel stale.

### One Week-1 metric
**`% of created hangouts that get at least 1 non-host join within 30 minutes`.**

Total posts or installs can look good without real liquidity. If someone posts *"Chai at Nescafe in 20 min"* and nobody joins, they probably won't post again. If a good chunk of hangouts fill quickly, both hosts and joiners trust the app and come back.

### Biggest risk & one change to reduce it
**Risk: No-shows** (plus first-time trust anxiety). If 3 people join a 4-person hangout and only 1 shows up, the host churns.

**Change:** Add a 1-tap **"On my way"** check-in nudge 15 minutes before start time (alongside college email verification). If someone doesn't confirm or taps *"Can't make it"*, their spot goes right back on the feed.

## Tests

`flutter test` covers:
- Auth rules (`AuthRules`): name, email, and password validation.
- Pure rules (`HangoutRules`): join open, reject full, reject duplicate join, leave/reopen full hangout, host auto-join, input validation bounds, upcoming window + grace buffer, sorting.
- Local repo (`MockLocalHangoutRepository`): cold-start persistence, corrupted JSON fallback, capacity enforcement.
- Controller (`HangoutsController`): sorted load, optimistic join, double-tap guard, rollback on failure/exception, filter derivations.
- Widget (`HangoutCard`): last-spot urgency, disabled full button, enabled leave on a full joined hangout.
