# STATUS — resume here

_Last updated: 2026-12-06._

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

A working prototype through **Milestone 8**: the app now syncs shared machine state
with a **custom FastAPI backend** (`server/`) over HTTP + a WebSocket, with reconnect
and an offline fallback to last-known/sample data. Sign-in is still the hardcoded
gate (Milestone 9 replaces it with real accounts). Milestone 10 is partial.

> **▶ RESUMED (2026-12-06) — server only.** The developer resumed **Milestone 8**
> and asked to build out the server directly, so we did steps **8.2** (`/claim`,
> `/pickup`, `/nudge` + the finishing tick) and **8.3** (`/ws` WebSocket + live
> broadcast) **before** the Milestone 9 login rework — deferring the earlier "M9
> first" ordering — then **8.4** (the app-side `LaundryService` networking client),
> **8.5** (wiring it into `LaundryStore`, with the server now the source of truth for
> machine state), and **8.6** (server-URL config, reconnect, offline fallback).
> **Milestone 8 is now complete; Milestone 9 (accounts/auth) is next and not yet
> started.** A separate **demo build** lives on the Desktop (see **"Demo copy"**
> below) and is unaffected.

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
| 8 Shared status (custom FastAPI server) | ✅ 8.1–8.6 done |
| 9 Accounts & persistent session (server) | ◐ reworked, not started |
| 10 Permissions & polish | ◐ partial (notification-denial done; camera permission handled; push deferred) |

**Milestone 8 is a custom Python + FastAPI server, not Firebase** (decision
2026-12-01). The app talks to it over HTTP + a WebSocket; it holds shared machine
status and nudges; the hardcoded sign-in stays and the server trusts the client for
now. Full plan in [`AGENDA.md`](AGENDA.md) (sub-steps 8.1–8.6); contract in
[`SERVER_API.md`](SERVER_API.md); how to run it in
[`SERVER_SETUP.md`](SERVER_SETUP.md).

**Where we are in M8:** **all sub-steps 8.1–8.6 done — Milestone 8 complete.** The
`server/` scaffold has an
in-memory state module (same 32 buildings as `SampleData`) serving `GET /health` +
`GET /state`, the write endpoints `POST /claim` `/pickup` `/nudge` with a 1-second
finishing tick (flips `inUse` → `finished` when a cycle ends), and a `WS /ws` that
sends a `snapshot` on connect then broadcasts `machineUpdated` / `nudge` events
(including the tick's changes) so clients converge live without polling. Endpoints
mirror the app's `LaundryStore` semantics (5-min grace, same validation/errors) and
return the updated machine; timestamps are ISO-8601 with an offset. **The server
side of Milestone 8 is complete.** On the app side, step **8.4** added
`UR Laundry/LaundryService.swift` — a standalone Swift networking client (wire DTOs +
`fetchState`/`claim`/`pickup`/`nudge` over HTTP + an `events()` WebSocket stream of
`LaundryEvent`s). Step **8.5** wired it into `LaundryStore`: on launch the store
`connect()`s (loads `/state`, then applies live `/ws` events), the server owns the
`inUse → finished` transition (the local tick only advances the displayed countdown),
and `claim`/`markPickedUp`/`nudge` are now `async` server calls. Incoming `nudge`
events raise a local notification only when they name `currentUserDisplayName`; failed
actions surface via `lastErrorMessage` (an alert). ContentView calls are wrapped in
`Task { await … }`.

> **▶ MANUAL STEP (done by developer for 8.5):** the app reaches the dev server over
> **http://localhost**, which iOS App Transport Security blocks by default. The
> developer adds, in the **UR Laundry** target → **Info** tab → **App Transport
> Security Settings** (Dictionary) → **Allow Local Networking = YES**
> (`NSAppTransportSecurity` → `NSAllowsLocalNetworking`). Without it the store's
> network calls fail and the app shows sample data / a "couldn't reach the server"
> alert. The code compiles regardless; only the live run needs this.

Step **8.6** finished Milestone 8: `ServerSettings` persists the server base URL in
`UserDefaults` (default `http://localhost:8000`), editable from a **gear → Laundry
Server** sheet so a physical device can point at the Mac's LAN address; `connect()`
is now a **reconnect loop** with backoff that re-fetches `/state` and reopens `/ws`
after a drop; `connectionState` (`connecting`/`connected`/`offline`) drives a top
**connection banner**, and the last-known state is kept while offline.

> **⚠️ Build-config note (2026-12-06):** adding the ATS exception created
> `UR-Laundry-Info.plist`. It lives at the **repo root** (deliberately *outside* the
> `UR Laundry` synchronized group, so it isn't double-added as a bundle resource),
> and the target's **Info.plist File** build setting is
> `$(SRCROOT)/UR-Laundry-Info.plist`. Don't move it back into `UR Laundry/`.

**Milestone 8 is complete.** **Immediate next: Milestone 9** — accounts & persistent
session (server-side accounts, seeded + self sign-up, non-expiring Keychain token,
auto-login, explicit Log out, account-owned display name). Sub-steps 9.1–9.5 are in
[`AGENDA.md`](AGENDA.md); auth contract in [`SERVER_API.md`](SERVER_API.md).

**Login rework (Milestone 9) is still pending** and no longer blocks the server
work. The hardcoded `urstudent`/`meliora` gate is to be replaced by **real
server-side accounts with a persistent, auto-login session** (decisions 2026-12-01):
seeded accounts + in-app self sign-up, display name owned by the account, a
non-expiring token in the Keychain, no more background sign-out, and an explicit Log
out. Sub-steps 9.1–9.5 are in [`AGENDA.md`](AGENDA.md); auth contract in
[`SERVER_API.md`](SERVER_API.md).

## Verification status (pick up here next session)

Everything below **builds green** (`BuildProject` succeeds). What the developer has
run on-device vs. what still needs a manual run:

| Item | State |
|------|-------|
| Server 8.1–8.3 (REST + tick + `/ws`) | ✅ verified live (curl + WebSocket) |
| App 8.4 `LaundryService` | ✅ compiles; DTO/event decoding checked |
| App 8.5 wiring (claim/pickup/nudge + live sync) | ✅ verified by developer |
| App 8.6 (reconnect / offline banner / server-URL sheet) | ⏳ **built, not yet run through the checklist** |
| Swipe-bug fix (`allowsFullSwipe: false`, BUGLIST #1) | ⏳ **built, not yet verified in the simulator** |
| Cross-device **nudge** (two simulators) | ⏳ **not yet tested** — see below |

**Two-simulator nudge test (not yet done):** run the app on two simulators (both
reach the server at `http://localhost:8000` with no change). Sign in with **different**
display names (e.g. Athena / Kristel). Athena claims a 1-min cycle; after it finishes
and the **5-minute grace** elapses, Kristel nudges it, and Athena's device should get
a "Pickup reminder" local notification. The 5-min grace makes this slow — an option on
the table is to **temporarily lower `gracePeriod`** (5 min) in both
`LaundryStore.swift` **and** the server's `state.py` (`GRACE_PERIOD_SECONDS`) to ~20s
for testing, then restore. Not yet done; ask the developer before changing it.

## Demo copy (standalone "virtual simulator")

On 2026-12-01 we branched a separate, self-contained demo from this project:

- **Location:** `~/Desktop/UR Laundry Demo` (a full copy of this repo). It is
  **not** this project — changes here do **not** affect it, and vice versa.
- **Purpose:** run as a standalone simulator in the iOS Simulator — no server, no
  real login. Its differences are documented in its own
  `~/Desktop/UR Laundry Demo/docs/DEMO.md`.
- **What differs from this project:**
  - `LaundryModels.swift` → `SampleData.makeMachines()` gives each building a
    **random 4–10 washers** and the **same number of dryers**, each machine an
    **independently random** status (free / inUse with 3–45 min countdown /
    finished 0–15 min ago), random occupant from `sampleOccupants`. Regenerates per
    launch.
  - `ContentView.swift` → **username-only login**: the password field and the
    `DemoCredentials` (`urstudent`/`meliora`) gate were removed; any non-empty
    username signs in. `SignInView` simplified accordingly.
- **Status:** edits pass `swiftc -parse`; the developer was going to **build/run it
  in Xcode** (our `BuildProject` tool is bound to whichever project is open, so it
  couldn't build the Desktop copy). The developer may continue the demo in a
  separate session. If a type error turns up on build, fix it in the copy.
- **This project (the original) was left untouched by the demo work.**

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
- **`LaundryService.swift`** — Milestone 8.4 networking client for the custom
  server. Wire DTOs (`MachineDTO`/`BuildingDTO`/`SnapshotDTO`, separate from the
  app's value types since the server omits `id`/`remainingSeconds`), async REST calls
  (`fetchState`/`claim`/`pickup`/`nudge`) that map non-2xx + `{"detail":…}` to
  `LaundryServiceError`, and `events()` — an `AsyncThrowingStream<LaundryEvent>` over
  a `URLSessionWebSocketTask` (`snapshot`/`machineUpdated`/`nudge`). Base URL comes
  from `ServerSettings` (persisted in `UserDefaults`, default `http://localhost:8000`,
  editable in-app — 8.6). Wired into `LaundryStore` as of 8.5.
- **`LaundryStore.swift`** — `@MainActor @Observable` state the UI observes, synced
  with the server (8.5). Holds `buildings`, a `now` (ticked each second),
  `currentUserDisplayName`, and `lastErrorMessage`. `connect()` loads `/state` then
  applies live `/ws` events (`snapshot`/`machineUpdated`/`nudge`), preserving machine
  ids across updates. `claim`/`markPickedUp`/`nudge` are **async** server calls (apply
  the result + schedule/cancel the owner's reminders); `isNudgeable` is the local
  grace check. The 1-second `tickTask` only advances `now` and re-derives
  `remainingSeconds` from `cycleEndsAt` — **the server owns the `inUse → finished`
  transition** and broadcasts it. A `nudge` event raises a local notification only
  when its occupant equals `currentUserDisplayName`. `gracePeriod = 5 min`. As of 8.6
  `connect()` is a **reconnect loop** (backoff) exposing `connectionState`
  (`connecting`/`connected`/`offline`); `updateServerURL(_:)` repoints the service and
  reconnects. Offline keeps the last-known state.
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
- **Machine lifecycle:** free → in use (claim, with `cycleEndsAt`) → finished (the
  **server's** tick flips it when `cycleEndsAt` passes, sets `finishedAt`, and
  broadcasts) → free (owner taps **Picked up**). Never auto-frees. Since 8.5 the
  server is the source of truth; the app applies its events.
- **Countdown** is time-accurate (derived from `cycleEndsAt`), not decremented; the
  local tick only refreshes the displayed value.
- **Nudge** only after `finishedAt + 5 min`; blocked while in use / within grace. The
  owner's device raises the local notification on the server's `nudge` event.
- **QR claim:** tap **Scan** in the toolbar → scan a code on a physical device (or
  swipe → **Claim** in DEBUG simulator). Code format: `urlaundry:<building>:<kind>:<number>`.
- **Simulate-scan** (claiming) is **DEBUG-only** (`#if DEBUG`), compiled out of
  Release.

## How to build / run / verify

- **Start the server first** (shared state lives there now). From the repo root:
  `cd server && .venv/bin/python3 -m uvicorn app:app --reload --host 0.0.0.0 --port 8000`
  (full setup in [`SERVER_SETUP.md`](SERVER_SETUP.md)). Without it the app shows an
  **Offline** banner and falls back to last-known/sample data.
- Open `UR Laundry.xcodeproj` in **Xcode 26.6**, pick an **iOS 26** simulator,
  **Run (⌘R)**. Or use the Xcode `BuildProject` tool to compile.
- Sign-in credentials: **username** `urstudent`, **password** `meliora`. A wrong pair
  shows "Wrong username or password." and stays on the sign-in screen.
- First launch after sign-in: enter a display name, then **Continue**.
- Flow: pick a building → swipe a **free** machine → **Claim** (DEBUG) or tap
  **Scan** (physical device) → set minutes → watch it count down → finishes →
  **Picked up**, or after 5 min **Nudge**. Allow notifications to see reminders/nudges.
- **Change the server address** in-app via the **gear** on the building list (Laundry
  Server sheet) — e.g. a Mac's LAN IP for a physical device. Persisted in `UserDefaults`.
- **Two-simulator test** (for cross-device sync / nudge): run the app on two
  simulators; both reach `http://localhost:8000` unchanged. Use **different** display
  names so nudge routing works. See "Verification status" above.
- Backgrounding the app signs you out; re-open to see the sign-in screen.

## Deferred work and its prerequisites

- **Milestone 8 (custom server)** — ✅ complete (see "Where we are"). The server keys
  machines by the stable `(building, kind, number)` triple, not the app's per-launch
  UUIDs, so ids survive restarts. The **App Transport Security** exception
  (`NSAllowsLocalNetworking`, in the root `UR-Laundry-Info.plist`) is in place so the
  app reaches the `http://localhost` dev server. Real APNs push (nudges while the app
  is **closed**) stays deferred — WebSocket events cover nudges only while the app is
  open/connected.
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
