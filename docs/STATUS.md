# STATUS — resume here

_Last updated: 2026-11-16._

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

A working **single-device** prototype through Milestone 9, plus the doable slice of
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
| 9 Sign in (hardcoded gate) | ✅ |
| 10 Permissions & polish | ◐ partial (notification-denial done; camera permission handled; push deferred) |

**Recommended next step:** Milestone 8 (Firebase shared state) — requires manual
setup (Firebase project, `GoogleService-Info.plist`, FirebaseFirestore package,
Push Notifications capability/APNs). All other single-device milestones are done.
Alternatively: add the `NSCameraUsageDescription` Info.plist key to unlock real
camera scanning on a physical device (a 2-minute manual Xcode step — see
`docs/SCANNING.md`).

## Architecture / file map

All Swift lives in `UR Laundry/UR Laundry/`:

- **`UR_LaundryApp.swift`** — `@main`. Attaches `.modelContainer(for: Profile.self)`
  (SwiftData).
- **`ContentView.swift`** — all the SwiftUI views (kept in one file for now; split
  later):
  - `ContentView` — root. 3-way routing: sign-in → display name (first launch only)
    → main app. Injects `LaundryStore` via `.environment`; requests notification
    permission on launch; shows the notification-denied banner; tracks scene phase to
    refresh permission state **and to sign out when backgrounded**.
  - `DemoCredentials` — the one hardcoded credential pair (`urstudent` / `meliora`).
  - `SignInView` — validates against `DemoCredentials`; shows an error on a wrong pair.
  - `DisplayNameView` — first-launch screen; prompts for the name other students see;
    saves to SwiftData.
  - `BuildingSelectionView` — lists `store.buildings`; navigates by `building.id`.
  - `MachineOverviewView` — Washers/Dryers sections for one building. Toolbar **Scan**
    button opens `QRScannerSheet`; swipe actions: **Claim** (DEBUG only, free
    machines), **Picked up** (finished), **Nudge** (finished + past grace). Hosts the
    Start Cycle sheet and handles scan results / errors.
  - `MachineRow` — one machine's icon (`LaundryIconView`), label, color-coded status,
    occupant, time.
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
- **`QRScanner.swift`** — real camera QR scanning:
  - `MachineQRCode` — format `urlaundry:<building>:<washer|dryer>:<number>` (e.g.
    `urlaundry:Burton:washer:1`). `parse(_:)` reads a scanned string; `payload(…)`
    generates the string to encode. Uses building names and machine numbers (not
    UUIDs) so codes survive app relaunches.
  - `QRScannerSheet` — the Scan screen. Checks `DataScannerViewController.isSupported`
    and the `NSCameraUsageDescription` Info key before requesting camera permission;
    shows `ContentUnavailableView` with helpful text in the simulator or on denied.
  - `QRCameraView` — `UIViewControllerRepresentable` wrapping
    `DataScannerViewController`; calls `onScan` with the first QR payload.
  - Needs `NSCameraUsageDescription` added in Xcode (manual step — see
    `docs/SCANNING.md`).
- **`LaundryIcon.swift`** — custom icon system:
  - `LaundryIcon` enum — one case per icon slot (`washer`, `dryer`, `logo`,
    `notificationsOff`). Raw value = asset name in `Assets.xcassets`. Falls back to
    an SF Symbol while no custom art has been added, so nothing breaks.
  - `LaundryIconView` — renders either the custom asset or the SF Symbol fallback.
  - See `docs/ICONS.md` for how to add custom artwork.

### Key behaviors (so you don't re-derive them)

- **Sign-in:** only `urstudent` / `meliora` (case-insensitive username, exact
  password) proceeds. Wrong pair shows an error. Backgrounding the app clears
  `isSignedIn`, so the login screen appears fresh on return.
- **Display name:** captured on first launch after sign-in, stored in SwiftData
  `Profile`. Not re-asked unless the record is deleted.
- **Machine lifecycle:** free → in use (claim, with `cycleEndsAt`) → finished (timer
  hits 0, sets `finishedAt`) → free (owner taps **Picked up**). Never auto-frees.
- **Countdown** is time-accurate (derived from `cycleEndsAt`), not decremented.
- **Nudge** only after `finishedAt + 5 min`; blocked while in use / within grace.
- **QR claim:** tap **Scan** in the toolbar → scan a code on a physical device (or
  swipe → **Claim** in DEBUG simulator). Code format: `urlaundry:<building>:<kind>:<number>`.
- **Simulate-scan** (claiming) is **DEBUG-only** (`#if DEBUG`), compiled out of
  Release.

## How to build / run / verify

- Open `UR Laundry/UR Laundry.xcodeproj` in **Xcode 26.6**, pick an **iOS 26**
  simulator, **Run (⌘R)**. Or use the Xcode `BuildProject` tool to compile.
- Sign-in credentials: **username** `urstudent`, **password** `meliora`. A wrong pair
  shows "Wrong username or password." and stays on the sign-in screen.
- First launch after sign-in: enter a display name, then **Continue**.
- Flow: pick a building → swipe a **free** machine → **Claim** (DEBUG) or tap
  **Scan** (physical device) → set minutes → watch it count down → finishes →
  **Picked up**, or after 5 min **Nudge**. Allow notifications to see reminders/nudges.
- Backgrounding the app signs you out; re-open to see the sign-in screen.

## Deferred work and its prerequisites

- **Milestone 8 (Firebase shared state)** — needs manual setup: Firebase project,
  `GoogleService-Info.plist`, FirebaseFirestore Swift Package, and — for FCM push
  nudges — an Apple Push key + Push Notifications capability + APNs config. Machine
  UUIDs are per-launch (sample data); sharing needs stable ids (seed Firestore once).
- **Camera permission Info.plist key** — `NSCameraUsageDescription` must be added
  manually in Xcode (Target → Info tab → add key). Without it the scanner shows
  "Camera not set up." See `docs/SCANNING.md`.
- **Push notifications** — part of deferred Milestone 8 / FCM work.

## Open questions (non-blocking)

- Display-name **uniqueness** between students and whether a name can be **edited**.
- **Real UR machine data** (per-building counts/layout); buildings are real, machines
  are sample.
- Exact **wireframe** layouts (live in the CS 211 report images).

## Possible future milestones (not yet in AGENDA)

Edit display name; a machine detail screen; `LaundryStore` unit tests
(claim/tick/finish/grace/nudge); real machine data; custom Figma artwork for icon
slots (see `docs/ICONS.md`).

## Reminders about process (from AGENTS.md)

Small steps; say the plan before editing; build after; keep `docs/` current in the
same step; give the developer a verification checklist (with breakpoints); suggest a
commit message (developer commits). Target is **iOS 26 / Xcode 26.6**, project default
concurrency — never lower the deployment target or disable concurrency checking to
silence an error. Never change build settings / Info.plist / entitlements /
capabilities silently — name the exact Xcode location and let the developer do it.
