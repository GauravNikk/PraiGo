# PRAiGO — Join a Hangout (`PROJECT.md`)

> **Master Product, Design System & Engineering Specification**  
> Purpose: Single source of truth for building the **PRAiGO Senior Product Engineer Take-Home** ("Join a hangout") — structured so both human engineers and AI coding agents follow identical architecture, UI, state, and testing rules.

---

## 1. Assignment Snapshot & Acceptance Criteria

**Context:** PRAiGO helps college students start and join spontaneous hangouts on campus (for example: chai in 20 minutes, a pickup game, or a study session).

**Deadline:** End of day **Thursday, December 24, 2026**  
**Submission:** Public GitHub repository link + runnable `README.md` (optional short screen recording)

### Core Must-Have Requirements
| # | Requirement | Acceptance Criteria |
| --- | --- | --- |
| 1 | **Upcoming Hangouts Feed** | Lists hangouts happening in the next few hours showing **title**, **place**, **start time**, and **spots left**. |
| 2 | **Create Hangout** | Users can create a new hangout with **title**, **place**, **start time** (next few hours), and **maximum number of people**. |
| 3 | **Join & Leave (Instant State)** | Joining or leaving updates **spots left** immediately. Nobody can join a **full** hangout (`spotsLeft == 0`), and users cannot double-join the same hangout. |
| 4 | **State Management** | Built with **Riverpod** (`flutter_riverpod`) using predictable immutable state and optimistic updates. |
| 5 | **Persistence** | Mock seed data + local persistence (`shared_preferences`) out of the box; **Supabase** backend wired cleanly as an optional bonus via a repository adapter. |
| 6 | **Unit Tests** | Automated tests covering join/leave business logic and edge cases (full capacity, duplicate join, leave when not joined, host auto-join, capacity bounds). |
| 7 | **Product Note (<= 1 page in README)** | Covers: (1) who the first screen is for & what was left out on purpose, (2) one Week-1 metric & why, (3) biggest risk & one change to reduce it. |

### Evaluation Focus
Reviewers will specifically inspect:
1. Code structure & separation of concerns
2. State handling (Riverpod architecture, optimistic updates, error recovery)
3. Unit tests & edge-case coverage
4. Product thinking in the README product note

---

## 2. Tech Stack & Package Decisions

Keep the stack modern, lean, and reviewer-friendly (no bloated packages that slow down `flutter pub get` or reviewers trying to run it in 60 seconds).

| Layer | Choice | Rationale |
| --- | --- | --- |
| **Framework** | Flutter (stable, Dart 3.x, Material 3) | Clean cross-platform target (Android, iOS, Web preview). |
| **State Management** | `flutter_riverpod` (`^2.6.x`) | Explicitly requested; `Notifier` / `AsyncNotifier` keeps business logic testable without `BuildContext`. |
| **Routing** | `go_router` (`^14.x`) | Declarative deep-linkable routes (`/feed`, `/hangouts/new`, `/hangouts/:id`). |
| **Responsiveness** | `flutter_screenutil` (`^5.9.x`) + native `LayoutBuilder` constraints | Design baseline `390 x 844`, clamped max card width (`520dp`) on tablet/web so Gen-Z mobile proportions never stretch awkwardly. |
| **Loading UI** | `shimmer` (`^3.0.x`) | Tasteful skeleton shimmer cards for initial feed fetch & pull-to-refresh. |
| **Typography** | `google_fonts` (`Plus Jakarta Sans` + `Space Grotesk` + `JetBrains Mono`) | Crisp neo-grotesk Gen-Z editorial aesthetic with tabular numerals for countdowns & spot counters. |
| **Formatting** | `intl` | Clean relative/localized time formatting (`Today, 5:30 PM`, `in 20m`). |
| **Local Storage (Default)** | `shared_preferences` | Zero setup, instant run for reviewers; persists created hangouts & joined IDs across restarts. |
| **Remote Backend (Bonus)** | `supabase_flutter` (behind `HangoutRepository`) | Optional `--dart-define=USE_SUPABASE=true` switch; zero breakage when env vars are absent. |
| **Testing** | `flutter_test` + `mocktail` | Fast pure-Dart unit tests for join logic + Riverpod `ProviderContainer` tests + optional widget test. |
| **Unique IDs** | `uuid` | Collision-free local hangout IDs before server sync. |
| **Haptics** | Built-in `HapticFeedback` | Tactile feedback on Join / Leave / Create actions (`lightImpact` / `mediumImpact`). |

> **Zero-Codegen Speed Tip:** For a 3–4 hour take-home, prefer clean hand-written immutable Dart models (`const`, `copyWith`, `==`, `hashCode`, `fromJson`/`toJson`) over `build_runner`/`freezed` so reviewers can clone and run `flutter test && flutter run` immediately with zero generation step. Add `freezed` only if expanding beyond the take-home scope.

---

## 3. Modern Gen-Z Professional UI Design System

### Design Direction & Real-World References
Blend the best traits of three modern mobile references:
- **Partiful** — high-energy spontaneity, expressive pill chips, playful urgency without clutter.
- **Luma** — editorial cleanliness, strong typographic hierarchy, crisp 1px hairline borders, generous whitespace.
- **Linear Mobile** — tactile micro-interactions, ultra-clean dark/light surface contrast, tabular numeric badges, zero visual noise.

**Avoid:** Default Material 2 blue headers, heavy drop shadows, noisy neon gradients everywhere, tiny unreadable gray text, or bloated multi-tab chrome.

### Color Tokens (Light-First + Full Dark Mode Support)

| Token | Light Mode | Dark Mode | Usage |
| --- | --- | --- | --- |
| `bgCanvas` | `#F7F6F2` (Warm Off-White) | `#0D0E12` (Obsidian) | App background |
| `bgSurface` | `#FFFFFF` | `#16181F` | Hangout cards, bottom sheets, inputs |
| `bgSurfaceAlt` | `#EFECE6` | `#1F222C` | Chips, shimmer base, secondary pills |
| `borderSubtle` | `#E4E0D8` | `#2A2E3B` | Crisp 1px card/input hairline borders |
| `textPrimary` | `#111318` | `#F5F6FA` | Titles, headers, primary buttons |
| `textSecondary` | `#5C616E` | `#9CA3B4` | Location, metadata, helper labels |
| `accentPrimary` | `#FF5733` (Campus Coral) | `#FF6B4A` | Live urgency, key CTAs, active chips |
| `accentVolt` | `#D7F94D` (Electric Volt) | `#D7F94D` | "Joined" pill / "Happening Now" highlight (dark text `#111318` for WCAG >= 4.5:1) |
| `statusOpen` | `#16A34A` | `#22C55E` | Open spots badge |
| `statusLow` | `#D97706` | `#F59E0B` | 1 spot left urgency |
| `statusFull` | `#6B7280` | `#6B7280` | Full / disabled join button |
| `statusError` | `#DC2626` | `#F87171` | Validation errors, rollback snackbars |

### Typography Scale
- **Display / Screen Header:** `Space Grotesk`, 26–28sp, Bold (`w700`), `-0.5` letter spacing (e.g., *"Happening now"*).
- **Card Title:** `Plus Jakarta Sans`, 17sp, SemiBold (`w600`), max 2 lines, ellipsis.
- **Body / Place:** `Plus Jakarta Sans`, 14sp, Medium (`w500`), `#5C616E`.
- **Metadata / Counters / Countdown:** `JetBrains Mono` (or `fontFeatures: [FontFeature.tabularFigures()]`), 12sp, SemiBold (`w600`) — keeps `"2 left"` and `"in 18m"` from jumping width during live updates.

### Spacing, Radius & Elevation Rules
- **Grid:** 4pt base unit (`8`, `12`, `16`, `20`, `24`).
- **Screen Horizontal Padding:** `16.w` (clamped for wide screens).
- **Card Radius:** `20.r`; Pills/Buttons: `999.r` (full capsule) or `14.r`.
- **Elevation:** Flat editorial cards — `0` elevation + `1px` `borderSubtle` stroke (never muddy Material shadows).
- **Touch Targets:** Minimum `48 x 48 dp` for every button, chip, and interactive row.

### Core UI Component Checklist
1. **Hangout Card (`HangoutCard`)**
   - Top row: Urgency pill (`in 18m`, `in 1h 10m`) + Category emoji tag (`Chai`, `Sports`, `Study`, `Walk`) + subtle `Full` or `Joined` pill.
   - Main content: Bold 1–2 line title + Pin icon + Place name + exact formatted start time.
   - Bottom row: Mini avatar stack (initials) + tabular **Spots Left meter/pill** (slim progress bar + `"3 spots left"` / `"1 spot left!"` / `"Full"`) + single crisp primary CTA (`Join` / `Joined · Leave` / `Full`).
2. **Skeleton Shimmer (`HangoutCardShimmer`)**
   - Matches exact height and geometry of `HangoutCard` using `shimmer` package so zero layout jump occurs when real data lands.
3. **Create Hangout Bottom Sheet / Screen (`CreateHangoutScreen`)**
   - Clean progressive form: Title, Place (with optional quick campus chips like `Library Lawns`, `Nescafe`, `Basketball Court`), Start Time quick chips (`+15m`, `+30m`, `+1h`, `+2h`, `Custom`), Max People stepper (`2` to `20`), and live preview line showing *"3 spots will be open after you join as host"*.
4. **Filter Row (`TimeWindowFilterBar`)**
   - Simple horizontal capsule chips: `All`, `Next 1 hr`, `Joined` (clean, fast, zero clutter).
5. **Empty / Error States (`EmptyStateView`)**
   - Friendly campus copy (*"No hangouts in the next few hours. Start a chai run?"*) + primary `"Start a hangout"` CTA.

### Responsive Design Rule (`flutter_screenutil` Guardrail)
- Initialize `ScreenUtilInit(designSize: const Size(390, 844), minTextAdapt: true, splitScreenMode: true)`.
- **Never** blindly scale huge text or full-width containers on tablets/web: wrap main scrollable content in `Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520)))`.
- Prefer `.r` / `.w` / `.h` sparingly for spacing and radii; keep body font sizes accessible with `MediaQuery.textScalerOf(context).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.25)`.

---

## 4. Mandatory Rules for Developers & AI Agents

Every human contributor or AI agent implementing this repository **MUST** obey these rules:

1. **Strict Layer Boundaries:** UI widgets (`presentation/`) MUST NOT import `data/` implementations, `shared_preferences`, or `supabase_flutter` directly. All reads/writes go through Riverpod providers calling abstract `HangoutRepository` or domain use-cases.
2. **Pure Domain Logic:** All join/leave rules (`canJoin`, `joinHangout`, `leaveHangout`, `spotsLeft`, `isFull`) live in pure Dart inside `domain/` with zero Flutter widget imports so unit tests run in milliseconds.
3. **Immutable State Only:** Never mutate lists or models in place. Always return new instances via `copyWith` or unmodifiable lists so Riverpod reliably triggers rebuilds.
4. **No Fake Over-Engineering:** Avoid unnecessary code generation, heavy DI containers (use Riverpod providers directly), or complex state machines where simple sealed classes/AsyncValue work cleanly.
5. **Graceful Optimistic Updates:** On `join()` / `leave()`, update UI state immediately (0ms perceived latency) and automatically roll back to the previous snapshot + show a subtle error snackbar if repository persistence throws.
6. **Hard Capacity & Idempotency Guard:**
   - Joining a hangout when `isFull == true` returns a typed failure (`HangoutFullFailure`).
   - Joining when already joined is safely guarded (`AlreadyJoinedFailure` or idempotent no-op depending on domain method — clearly tested).
   - Leaving when not joined returns a typed failure (`NotJoinedFailure`).
   - Creating a hangout automatically adds the current user (`currentUserId`) as the host/first attendee (so `maxPeople = 4` starts with `3 spots left`).
7. **Zero Hardcoded UI Strings for Magic Values:** Centralize theme colors, spacing, animation durations, and seed campus locations inside `core/constants/` and `core/theme/`.
8. **Accessibility & Polish:** Every interactive button has `Semantics` or clear tooltip labels, minimum `48dp` tap height, WCAG >= 4.5:1 contrast, and `HapticFeedback.lightImpact()` on join/leave.
9. **Test-First Verification:** Before finishing implementation, run `flutter analyze` (zero errors/warnings) and `flutter test` (all unit & widget tests passing).
10. **Clean Git & Submission Hygiene:** Keep commits logical (`feat(domain): ...`, `feat(data): ...`, `feat(ui): ...`, `test: ...`). Never commit `.env` files, Supabase service keys, or unused boilerplate.

---

## 5. Quality Gates & Definition of Done

- [ ] `flutter pub get` works cleanly on a fresh clone with zero manual setup.
- [ ] `flutter analyze` reports **0 issues**.
- [ ] `flutter test` passes **100%** (minimum 8+ meaningful tests covering join/leave, capacity, duplicate join, create validation, and Riverpod notifier optimistic rollback).
- [ ] App runs in **Mock + Local Persistence mode** by default (no API keys required).
- [ ] Supabase adapter implemented cleanly behind `HangoutRepository` (optional bonus via `--dart-define=USE_SUPABASE=true`).
- [ ] Feed shows shimmer skeleton on load, real-time spot updates on join/leave, disabled state when full, and clean empty state.
- [ ] `README.md` includes <= 1-page Product Note, setup instructions, and architecture overview.
