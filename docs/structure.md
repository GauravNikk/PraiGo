# PRAiGO — Repository Architecture & Folder Structure (`STRUCTURE.md`)

> **Clean Architecture + Feature-First Flutter Structure**  
> Designed to be small enough for a 3–4 hour take-home while clearly demonstrating senior-level separation of concerns, testability, and effortless future scaling from local mock storage to Supabase.

---

## 1. Directory Tree

```text
praigo_hangouts/
├── android/
├── ios/
├── test/
│   ├── features/
│   │   └── hangouts/
│   │       ├── domain/
│   │       │   └── hangout_rules_test.dart        # Pure Dart join/leave/capacity unit tests
│   │       ├── data/
│   │       │   └── local_hangout_repo_test.dart   # Persistence & serialization tests
│   │       └── presentation/
│   │           ├── hangouts_controller_test.dart  # Riverpod optimistic update & rollback tests
│   │           └── hangout_card_test.dart         # Optional focused widget test (Full vs Open)
├── lib/
│   ├── main.dart                                  # App bootstrap, ProviderScope, optional Supabase init
│   ├── app.dart                                   # MaterialApp.router, ScreenUtilInit, ThemeMode
│   │
│   ├── core/
│   │   ├── config/
│   │   │   └── app_env.dart                       # Reads --dart-define (USE_SUPABASE, URL, ANON_KEY)
│   │   ├── constants/
│   │   │   ├── app_constants.dart                 # Default time window, max capacity bounds, mock user
│   │   │   └── campus_presets.dart                # Quick campus locations & hangout category emojis
│   │   ├── errors/
│   │   │   └── hangout_failure.dart               # Sealed failure types (Full, AlreadyJoined, NotJoined, Network)
│   │   ├── router/
│   │   │   └── app_router.dart                    # go_router config & typed route names
│   │   ├── theme/
│   │   │   ├── app_colors.dart                    # Light/Dark semantic color tokens (Gen-Z palette)
│   │   │   ├── app_typography.dart                # Space Grotesk + Plus Jakarta Sans + JetBrains Mono
│   │   │   └── app_theme.dart                     # ThemeData builders (lightTheme, darkTheme)
│   │   └── utils/
│   │       ├── time_formatter.dart                # "in 18m", "Today, 5:30 PM", expiry checks
│   │       └── result.dart                        # Tiny sealed Result<T, F> helper (no dartz needed)
│   │
│   └── features/
│       └── hangouts/
│           ├── domain/                            # PURE DART — zero Flutter / IO imports
│           │   ├── entities/
│           │   │   └── hangout.dart               # Immutable Hangout entity + computed getters
│           │   ├── repositories/
│           │   │   └── hangout_repository.dart    # Abstract contract (fetch, create, join, leave)
│           │   └── rules/
│           │       └── hangout_rules.dart         # Pure business logic: validateCreate, applyJoin, applyLeave
│           │
│           ├── data/                              # DATA ADAPTERS — swappable backends
│           │   ├── datasources/
│           │   │   ├── mock_seed_data.dart        # Realistic college campus hangouts (chai, study, football)
│           │   │   └── local_storage_source.dart  # SharedPreferences JSON read/write
│           │   ├── models/
│           │   │   └── hangout_dto.dart           # JSON <-> Hangout entity mapping
│           │   └── repositories/
│           │       ├── mock_local_hangout_repository.dart  # Default zero-setup repo
│           │       └── supabase_hangout_repository.dart    # Bonus optional Supabase repo
│           │
│           └── presentation/                      # FLUTTER + RIVERPOD UI
│               ├── providers/
│               │   ├── hangout_providers.dart     # repoProvider, currentUserProvider, filterProvider
│               │   └── hangouts_controller.dart   # AsyncNotifier managing feed + optimistic join/leave
│               ├── screens/
│               │   ├── feed_screen.dart           # Main upcoming hangouts feed + FAB + pull-to-refresh
│               │   ├── create_hangout_screen.dart # Clean create form with quick chips & validation
│               │   └── hangout_detail_screen.dart # Optional detail view (attendees list, share/leave)
│               └── widgets/
│                   ├── hangout_card.dart          # Gen-Z editorial card with spot meter & Join/Leave CTA
│                   ├── hangout_card_shimmer.dart  # Skeleton shimmer matching HangoutCard geometry
│                   ├── spot_progress_pill.dart    # Tabular spots-left badge + slim progress bar
│                   ├── attendee_avatar_stack.dart # Stacked initials circles
│                   ├── time_window_filter_bar.dart# All / Next 1 hr / Joined capsule chips
│                   └── empty_state_view.dart      # Friendly campus empty/error state
│
├── supabase/                                      # Bonus SQL migration (optional)
│   └── schema.sql                                 # tables + atomic join/leave RPC + RLS policies
├── PROJECT.md
├── STRUCTURE.md
├── DEVELOPER_README.md
├── APP_FLOW.md
├── pubspec.yaml
└── README.md                                      # Final GitHub README (adapted from DEVELOPER_README.md)
```

---

## 2. Clean Architecture Dependency Rule

Dependencies always point **inward**:

```text
presentation/  --->  domain/  <---  data/
```

- **`domain/`**: Pure Dart only. Knows nothing about Flutter widgets, `Riverpod`, `SharedPreferences`, `go_router`, or `Supabase`.
- **`data/`**: Implements `HangoutRepository` using either `MockLocalHangoutRepository` (default) or `SupabaseHangoutRepository` (bonus). Converts raw JSON/DTOs to domain `Hangout` entities.
- **`presentation/`**: Watches Riverpod providers (`hangoutsControllerProvider`, `filteredHangoutsProvider`) and dispatches user intents (`join(id)`, `leave(id)`, `create(input)`). Never contains raw capacity math or direct storage calls.

---

## 3. Core Domain Model & Business Rules

### `Hangout` Entity (Immutable)
```dart
class Hangout {
  final String id;
  final String title;
  final String place;
  final DateTime startTime;
  final int maxPeople;
  final String hostId;
  final String hostName;
  final List<String> attendeeIds; // Includes hostId when created
  final String category;          // e.g. 'chai', 'sports', 'study', 'walk'

  const Hangout({
    required this.id,
    required this.title,
    required this.place,
    required this.startTime,
    required this.maxPeople,
    required this.hostId,
    required this.hostName,
    required this.attendeeIds,
    this.category = 'chai',
  });

  int get joinedCount => attendeeIds.length;
  int get spotsLeft => (maxPeople - attendeeIds.length).clamp(0, maxPeople);
  bool get isFull => spotsLeft == 0;
  bool isJoinedBy(String userId) => attendeeIds.contains(userId);
  bool isHostedBy(String userId) => hostId == userId;
}
```

### Pure Rules (`hangout_rules.dart`)
- `applyJoin(Hangout hangout, String userId)`:
  1. If `hangout.isJoinedBy(userId)` -> fail with `AlreadyJoinedFailure`.
  2. If `hangout.isFull` -> fail with `HangoutFullFailure`.
  3. Otherwise return updated `Hangout` with `userId` appended to an unmodifiable copy of `attendeeIds`.
- `applyLeave(Hangout hangout, String userId)`:
  1. If `!hangout.isJoinedBy(userId)` -> fail with `NotJoinedFailure`.
  2. Otherwise return updated `Hangout` with `userId` removed.
- `isUpcomingWithinWindow(Hangout hangout, DateTime now, {Duration window = const Duration(hours: 6)})`:
  - Shows hangouts where `startTime` is after `now.subtract(const Duration(minutes: 15))` (small grace buffer for just-started hangouts) and within `window`.
- `validateCreateInput({title, place, startTime, maxPeople, now})`:
  - `title.trim()` non-empty (3–60 chars).
  - `place.trim()` non-empty (2–60 chars).
  - `startTime` must be in the future (or at least +5 min from now) and within next 24 hours.
  - `maxPeople` between `2` and `20`.

---

## 4. Riverpod Provider Graph

| Provider | Type | Responsibility |
| --- | --- | --- |
| `currentUserIdProvider` | `Provider<String>` | Current campus user ID (`'me_gaurav'` in mock mode; Supabase Auth UID in remote mode). |
| `hangoutRepositoryProvider` | `Provider<HangoutRepository>` | Swaps `MockLocalHangoutRepository` vs. `SupabaseHangoutRepository` based on `AppEnv.useSupabase`. |
| `hangoutFilterProvider` | `NotifierProvider<HangoutFilterNotifier, HangoutFilter>` | Holds active chip (`all`, `nextHour`, `joined`). |
| `hangoutsControllerProvider` | `AsyncNotifierProvider<HangoutsController, List<Hangout>>` | Loads feed, creates hangouts, performs **optimistic** `join()`/`leave()` with rollback on failure. |
| `filteredHangoutsProvider` | `Provider<AsyncValue<List<Hangout>>>` | Derives filtered & start-time-sorted list cleanly without duplicating state. |
| `hangoutByIdProvider` | `Provider.family<Hangout?, String>` | Looks up single hangout for `/hangouts/:id` detail screen. |
| `pendingActionIdsProvider` | `NotifierProvider<PendingActionIdsNotifier, Set<String>>` | Tracks in-flight join/leave IDs to prevent double-tap race conditions. |

---

## 5. `go_router` Route Map

| Route Name | Path | Screen | Notes |
| --- | --- | --- | --- |
| `feed` | `/` | `FeedScreen` | Initial route; pull-to-refresh + filter chips + FAB. |
| `createHangout` | `/hangouts/new` | `CreateHangoutScreen` | Full-screen modal-style route (slide-up transition). |
| `hangoutDetail` | `/hangouts/:id` | `HangoutDetailScreen` | Deep-linkable detail view; graceful fallback if ID missing. |

---

## 6. Bonus Supabase Schema (`supabase/schema.sql`)

When `USE_SUPABASE=true`, **atomic capacity enforcement** must happen inside PostgreSQL (not just client-side) to prevent race conditions when two students tap Join simultaneously on the last spot:

```sql
create table public.hangouts (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 60),
  place text not null check (char_length(place) between 2 and 60),
  category text not null default 'chai',
  start_time timestamptz not null,
  max_people int not null check (max_people between 2 and 20),
  host_id text not null,
  host_name text not null,
  created_at timestamptz not null default now()
);

create table public.hangout_attendees (
  hangout_id uuid references public.hangouts(id) on delete cascade,
  user_id text not null,
  joined_at timestamptz not null default now(),
  primary key (hangout_id, user_id)
);

-- Atomic Join RPC: locks the hangout row so capacity can never overflow
create or replace function public.join_hangout(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
as $$
declare
  v_max int;
  v_count int;
begin
  select max_people into v_max
  from public.hangouts
  where id = p_hangout_id
  for update;

  if not found then
    raise exception 'hangout_not_found';
  end if;

  if exists (
    select 1 from public.hangout_attendees
    where hangout_id = p_hangout_id and user_id = p_user_id
  ) then
    raise exception 'already_joined';
  end if;

  select count(*) into v_count
  from public.hangout_attendees
  where hangout_id = p_hangout_id;

  if v_count >= v_max then
    raise exception 'hangout_full';
  end if;

  insert into public.hangout_attendees (hangout_id, user_id)
  values (p_hangout_id, p_user_id);
end;
$$;
```

---

## 7. File & Naming Conventions

- Files: `snake_case.dart` matching primary class (`HangoutCard` -> `hangout_card.dart`).
- Providers: end with `Provider` (`hangoutsControllerProvider`).
- Repositories: abstract interface in `domain/repositories/` (`HangoutRepository`), concrete implementations prefixed with source (`MockLocalHangoutRepository`, `SupabaseHangoutRepository`).
- Tests: mirror `lib/` folder path and end with `_test.dart`.
- Widget constructors: `const` whenever possible; pass explicit `Key? key` or `super.key`.
