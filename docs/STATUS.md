# STATUS — resume here

_Last updated: 2026-11-15 (end of day)._

This is the single "pick up where we left off" document. If you're an assistant
starting fresh with no memory of this project, read **`AGENTS.md`** (how we work),
then this file (where we are), then proceed with the per-step loop in `AGENTS.md`.

## What this project is

**UR Laundry** — an iOS 26 / SwiftUI app for University of Rochester students to see
which dorm washers/dryers are free, claim one, run a cycle timer with reminders, and
nudge students who leave finished laundry behind. Full spec:
[`APP_OVERVIEW.md`](APP_OVERVIEW.md). Product decisions + rationale:
[`DECISIONS.md`](DECISIONS.md).

## Where we are

A working **single-device** prototype through Milestone 7, plus the doable slice of
Milestone 10. Everything runs off **local sample data**; no backend yet.

Milestone status (see [`AGENDA.md`](AGENDA.md) for the "done when" tests):

| Milestone | Status |
|-----------|--------|
| 0 Baseline builds | ✅ |
| 1 App shell & navigation | ✅ |
| 2 Data model | ✅ |
| 3 Building selection | ✅ |
| 4 Machine overview | ✅ |
| 5 QR scan / claim (+ display name) | ✅ |
| 6 Timer + lifecycle + local notifications | ✅ |
| 7 Nudge (grace period) | ✅ |
| 8 Shared status (Firebase) | ⏸ deferred |
| 9 Sign in (hardcoded gate) | ⬜ not started |
| 10 Permissions & polish | ◐ partial (notification-denial done; camera/push deferred) |

**Recommended next step:** Milestone 9 (enforce the hardcoded username/password,
show an error on a wrong pair, and capture the display name at first launch). It's
the only not-started, fully-doable milestone (M8 is blocked on manual Firebase
setup; the rest of M10 is blocked on the deferred camera/push features).

## Architecture / file map

All Swift lives in `UR Laundry/UR Laundry/`:

- **`UR_LaundryApp.swift`** — `@main`. Attaches `.modelContainer(for: Profile.self)`
  (SwiftData).
- **`ContentView.swift`** — all the SwiftUI views (kept in one file for now; split
  later):
  - `ContentView` — root. `isSignedIn` gate; injects `LaundryStore` via
    `.environment`; requests notification permission on launch; shows the
    notification-denied banner; tracks scene phase to refresh permission state.
  - `SignInView` — username + password fields (placeholder: any non-empty pair
    signs in; real check is M9).
  - `BuildingSelectionView` — lists `store.buildings`; navigates by `building.id`.
  - `MachineOverviewView` — Washers/Dryers sections for one building; swipe actions:
    **Claim** (DEBUG only, free machines), **Picked up** (finished), **Nudge**
    (finished + past grace). Hosts the Start Cycle sheet and the display-name prompt.
  - `MachineRow` — one machine's icon, label, color-coded status, occupant, time.
  - `ClaimSheetView` — Start Cycle sheet: display name (first use) + per-digit
    minutes wheels.
  - `NotificationsDisabledBanner` — shown when notifications are denied.
- **`LaundryModels.swift`** — value types `Machine`, `Building`, `MachineKind`,
  `MachineStatus` (plain `Codable`/`Sendable` structs/enums, **not** SwiftData), and
  `SampleData` (32 real UR buildings, sample machines, one seeded in-use + one seeded
  finished-past-grace).
- **`LaundryStore.swift`** — `@MainActor @Observable` source of truth. Holds
  `buildings` and a `now` (ticked each second). Methods: `claim(…minutes:)`,
  `markPickedUp`, `nudge`, `isNudgeable`. A 1-second `tickTask` derives
  `remainingSeconds` from `cycleEndsAt`, flips machines to `.finished` (recording
  `finishedAt`), and updates `now` so grace-period UI refreshes. `gracePeriod = 5 min`.
- **`LaundryNotifications.swift`** — local notifications only. `start()` (delegate +
  permission), `schedule` (5-min warning + at-zero done), `cancel` (on pickup),
  `sendNudge` (immediate), `isDenied()`.
- **`Profile.swift`** — SwiftData `@Model` holding the local user's `displayName`.

### Key behaviors (so you don't re-derive them)

- **Machine lifecycle:** free → in use (claim, with `cycleEndsAt`) → finished (timer
  hits 0, sets `finishedAt`) → free (owner taps **Picked up**). Never auto-frees.
- **Countdown** is time-accurate (derived from `cycleEndsAt`), not decremented.
- **Nudge** only after `finishedAt + 5 min`; blocked while in use / within grace.
- **Identity:** hardcoded sign-in gives no identity; the user enters a display name
  (SwiftData `Profile`), attached to claims/nudges. Prompted on first claim today.
- **Simulate-scan** (claiming) is **DEBUG-only** (`#if DEBUG`), compiled out of
  Release.

## How to build / run / verify

- Open `UR Laundry/UR Laundry.xcodeproj` in **Xcode 26.6**, pick an **iOS 26**
  simulator, **Run (⌘R)**. Or use the Xcode `BuildProject` tool to compile.
- Flow: sign in (any non-empty user/pass) → pick a building → swipe a **free**
  machine → **Claim** → set minutes → watch it count down → finishes → **Picked up**,
  or after 5 min **Nudge**. Allow notifications to see reminders/nudges.

## Deferred work and its prerequisites

- **Milestone 8 (Firebase shared state)** — needs manual setup you must do: a Firebase
  project, `GoogleService-Info.plist`, the FirebaseFirestore Swift Package, and — for
  the chosen **FCM push** nudges — an Apple Push key + the **Push Notifications
  capability** + APNs config. The assistant must not add packages/capabilities
  silently. Today's machine data uses per-launch UUIDs; sharing needs stable ids
  (seed Firestore once).
- **Real camera QR scanning** — not built (only DEBUG simulate-scan). Needs a physical
  device + `NSCameraUsageDescription` in Info.plist (a manual change).

## Open questions (non-blocking)

- Display-name **uniqueness** between students and whether a name can be **edited**.
- **Real UR machine data** (per-building counts/layout); buildings are real, machines
  are sample.
- Exact **wireframe** layouts (live in the CS 211 report images).

## Possible future milestones (not yet in AGENDA)

Real camera scanning; edit display name; a machine detail screen; `LaundryStore` unit
tests (claim/tick/finish/grace/nudge); real machine data.

## Reminders about process (from AGENTS.md)

Small steps; say the plan before editing; build after; keep `docs/` current in the
same step; give the developer a verification checklist (with breakpoints); suggest a
commit message (developer commits). Target is **iOS 26 / Xcode 26.6**, project default
concurrency — never lower the deployment target or disable concurrency checking to
silence an error. Never change build settings / Info.plist / entitlements /
capabilities silently — name the exact Xcode location and let the developer do it.
