# PRAiGO — App Flow & State Transitions (`APP_FLOW.md`)

> End-to-end user journeys, edge cases, loading/empty/error states, and optimistic Riverpod state reconciliation flows.

---

## 1. High-Level Navigation Flow

```mermaid
flowchart TD
    A["App Launch (main.dart)"] --> B{"USE_SUPABASE flag?"}
    B -- "false (default)" --> C["MockLocalHangoutRepository\n(Seed + SharedPreferences)"]
    B -- "true" --> D["SupabaseHangoutRepository\n(Remote Postgres + RPC)"]
    C --> E["FeedScreen (/)"]
    D --> E
    E --> F["Shimmer Skeleton Loading"]
    F --> G{"Feed Result"}
    G -- "Non-empty" --> H["Render HangoutCards\n(sorted by startTime ASC)"]
    G -- "Empty" --> I["EmptyStateView\n('Start a chai run?')"]
    G -- "Error" --> J["ErrorStateView + Retry"]
    H --> K["Tap 'Join' / 'Leave'"]
    H --> L["Tap Card -> HangoutDetailScreen (/hangouts/:id)"]
    E --> M["Tap '+ Host' FAB -> CreateHangoutScreen (/hangouts/new)"]
    I --> M
    M --> N["Validate & Create"]
    N -- "Success" --> E
```

---

## 2. Primary User Journeys

### Flow A — App Open & Feed Discovery
1. `ProviderScope` boots and initializes `hangoutsControllerProvider`.
2. While `fetchUpcomingHangouts()` runs (with a crisp ~250–350ms shimmer window in mock mode so reviewers can see the skeleton polish without feeling sluggish), `FeedScreen` renders **3 `HangoutCardShimmer` skeletons**.
3. Data returns filtered to upcoming hangouts (next few hours) and sorted chronologically (`startTime ASC` — soonest hangout on top).
4. Filter chips (`All`, `Next 1 hr`, `Joined`) filter the in-memory `AsyncValue` list instantaneously via `filteredHangoutsProvider` (zero extra network call).
5. Pull-to-refresh re-runs `refresh()` without flashing an ugly blank screen.

### Flow B — Create a Hangout
1. User taps the **"+ Start hangout"** pill FAB on `FeedScreen` (or CTA in `EmptyStateView`).
2. `go_router` navigates to `/hangouts/new` (`CreateHangoutScreen`) with a crisp slide-up modal transition.
3. User fills:
   - **Title** (e.g., `"Chai at Nescafe"`)
   - **Place** (free text or quick tap chip: `Nescafe`, `Library Lawns`, `Basketball Court`, `Main Canteen`, `Hostel 4 Common Room`)
   - **Category** emoji chip (`Chai`, `Sports`, `Study`, `Walk`, `Food`)
   - **Start Time** quick chips (`+15m`, `+30m`, `+1h`, `+2h`, or `Custom Time Picker`)
   - **Max People** stepper (`2` to `20`, default `4`) — live preview caption updates: *"You join as host — 3 spots left."*
4. Validation runs via `hangout_rules.dart`:
   - Inline helper errors shown immediately under invalid fields.
   - Submit button disables while submitting.
5. On submit:
   - `Hangout` is created with `hostId = currentUserId` and `attendeeIds = [currentUserId]`.
   - Repository persists the hangout.
   - Controller inserts/refreshes the feed so the new hangout appears immediately in chronological order.
   - `HapticFeedback.mediumImpact()` triggers, router pops back to `/`, and a subtle toast confirms *"Hangout live! Spots open: X"*.

### Flow C — Optimistic Join & Leave (with Rollback Safety)

```mermaid
sequenceDiagram
    actor U as Student
    participant UI as HangoutCard
    participant C as HangoutsController (Riverpod)
    participant R as HangoutRules (Pure Dart)
    participant Repo as HangoutRepository

    U->>UI: Tap "Join"
    UI->>C: join(hangoutId)
    C->>C: Guard: already in pendingActionIds? (ignore double-tap)
    C->>R: applyJoin(currentHangout, currentUserId)
    alt Full or Already Joined
        R-->>C: Failure (HangoutFullFailure / AlreadyJoinedFailure)
        C-->>UI: Show subtle feedback & abort
    else Valid Join
        R-->>C: Updated Hangout (spotsLeft - 1)
        C-->>UI: Emit optimistic state immediately (0ms UI update)
        UI->>UI: HapticFeedback.lightImpact + pill flips to "Joined"
        C->>Repo: joinHangout(hangoutId, currentUserId)
        alt Persistence Succeeds
            Repo-->>C: Success
            C->>C: Remove ID from pendingActionIds
        else Persistence Fails / Remote Race Condition ("hangout_full")
            Repo-->>C: Failure
            C-->>UI: Rollback to previous snapshot + Snackbar error
            C->>C: Remove ID from pendingActionIds
        end
    end
```

**Leave Flow** mirrors Join identically using `applyLeave(hangout, userId)`:
- Immediately increments `spotsLeft` by 1 and flips the button back from `Joined · Leave` to `Join`.
- If the hangout was previously **Full** (`0 left`), leaving immediately re-enables joining (`1 spot left!`).
- If repository fails, state cleanly rolls back to the pre-leave snapshot and shows a clear retry snackbar.

### Flow D — Full Hangout State
1. When `spotsLeft == 0` **and** `!hangout.isJoinedBy(currentUserId)`:
   - Progress bar fills 100% in muted slate (`statusFull`).
   - Badge reads `Full`.
   - Button is visually disabled (`Full`) and `onPressed` is `null` — tapping cannot trigger a join call.
2. When `spotsLeft == 0` **and** `hangout.isJoinedBy(currentUserId)`:
   - User *must still be able to leave!*
   - Pill reads `Full · You're in`.
   - CTA remains active as `Leave`.

---

## 3. Edge Cases Matrix

| Edge Case | Expected Behavior |
| --- | --- |
| Rapid double-tap on `Join` | Guarded by `pendingActionIdsProvider`; second tap ignored until first resolves. |
| Two students join the last spot concurrently (Supabase mode) | Postgres `SELECT ... FOR UPDATE` row lock inside `join_hangout` RPC allows 1st, rejects 2nd with `hangout_full`; 2nd client rolls back optimistically and shows *"Just filled up!"*. |
| User taps `Joined` filter when they haven't joined anything | Friendly filtered empty state (*"You haven't joined any hangouts yet."*) with `"View all"` reset button. |
| Hangout created for `+15m` with `maxPeople = 2` | Host counts as 1st attendee -> displays `1 spot left!` immediately. |
| Host taps `Leave` on their own hangout (MVP) | Allowed cleanly (`spotsLeft` increments), or shows optional subtle confirmation *"You're the host — still leave?"*. |
| User opens `/hangouts/unknown-id` deep link | Graceful fallback screen (*"This hangout isn't available anymore"*) with `"Back to feed"` button. |
| Corrupted local storage JSON | Catch parse error in `LocalStorageSource`, reset safely to clean seed data without crashing. |
| Very long title or location string | Truncate card title cleanly at 2 lines (`TextOverflow.ellipsis`) and place at 1 line; zero RenderFlex overflow. |
| Dark mode system toggle | Automatically swaps to obsidian Gen-Z dark palette with preserved >= 4.5:1 text contrast. |

---

## 5. Full Event & User Lifecycle (v2)

### Event Lifecycle
```mermaid
flowchart LR
    A["Upcoming\n(start > now)"] --> B["Live Window\n(0–5m after start: Join/Leave OPEN)"]
    B --> C["In Progress\n(>5m after start: Join/Leave LOCKED)"]
    C --> D["Ended\n(Manual by Host/Admin OR auto after duration)"]
    B --> D
    A --> D
    D --> E["Recap Views\n(Host / Joined / Late Viewer)"]
    E --> F["Run it again\n(1-tap pre-filled Create)"]
    A --> X["Deleted\n(Host or Main Admin only)"]
    C --> X
    D --> X
```

### User Roles & Lifecycle
- **Guest (unauthenticated):** Splash → Onboarding → Login / Register (with photo upload).
- **Email confirmation pending:** Clear notice shown on Register when `session == null` (`Confirm email` enabled).
- **Password policy:** `4–8` characters enforced in app (`AuthRules`) and matched to demo seed (`1234`).
- **Forgot / Reset password:** **`Forgot password?`** button on Login opens an explicit popup noting that password reset is **not yet enabled in this build**.
- **Student (signed in):** Browse active/upcoming feed (15/page pagination), join/leave within 5-min cutoff, toggle activity sub-plans (`I'm in`), open Google Maps directions, view masked member profiles (`/users/:id`), edit own profile/photo (`/profile`), view own participated/hosted history (`/history`).
- **Host (plan admin):** All student powers on their own plan + accept/decline join requests, remove non-host members, manually end plan, permanently delete plan, re-host with `Run it again`.
- **Main Admin (`admin@test.in`):** Full admin powers across **all** campus plans + sees **all** campus plans in `/history` (with Total / Active / Ended counts) + can end or delete any plan.
- **Session absent / logged out:** `/profile` and `/history` handle `null` session safely with a Log in CTA; Logout shows a confirmation dialog.
- **Automated feed keep-alive:** `supabase/auto_hangouts_cron.sql` uses `pg_cron` every 6 hours so Main Admin tops up the feed whenever fewer than 3 live hangouts exist.

---

## 4. UI State Mapping Summary

| State | Visual Representation |
| --- | --- |
| **Loading (initial)** | 3 stacked `HangoutCardShimmer` cards matching final height. |
| **Loaded (open spots > 1)** | Crisp white/surface card, green/neutral dot + `"X spots left"`, coral/dark `"Join"` pill. |
| **Loaded (1 spot left)** | Amber urgency badge `"1 spot left!"`, subtle urgency meter. |
| **Loaded (joined by user)** | Electric volt `"You're in"` pill, outlined `"Leave"` button. |
| **Loaded (full, not joined)** | Muted meter, `"Full"` badge, disabled button. |
| **Empty feed** | Minimal icon + campus copy + `"Start a hangout"` CTA. |
| **Action error (rollback)** | Floating dark snackbar at bottom explaining what happened, UI restored to truth. |
