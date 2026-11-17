# UR Laundry

## What it is

UR Laundry is an iOS app for University of Rochester students living on campus. It
shows which dorm washers and dryers are free or in use from anywhere on campus,
lets students claim a machine by scanning its QR code, runs a per-cycle timer with
notifications (5 minutes before and when done), and lets students "nudge" each
other to retrieve finished laundry.

For the full product description and a screen-by-screen breakdown, see
[`docs/APP_OVERVIEW.md`](APP_OVERVIEW.md). **To resume work, start with
[`docs/STATUS.md`](STATUS.md)** — it has current progress, architecture, and the
next step.

## Current state

A working **single-device** prototype through Milestone 9. Implemented: sign-in
gate (hardcoded credentials `urstudent` / `meliora`, wrong pair shows error),
first-launch display name capture, building selection (32 real UR buildings), machine
overview with live status, real camera QR scanning (`QRScannerSheet` on physical
device) + DEBUG simulate-scan, cycle timer with live countdown + local notifications
(5-min + done), finished→picked-up lifecycle, nudge after a 5-minute grace period,
graceful handling of denied notifications, custom icon system with SF Symbol
fallbacks, and sign-out on app background. Data is local sample data; cross-device
sharing (Firebase) is deferred. See [`docs/AGENDA.md`](AGENDA.md) for milestone
status and [`docs/STATUS.md`](STATUS.md) for details.

## Project layout

```
UR Laundry/                     <- repo root (git)
├── AGENTS.md                   <- working agreement (read first)
├── CLAUDE.md                   <- points to AGENTS.md
├── docs/                       <- project docs
│   ├── STATUS.md               <- resume here: progress, architecture, next step
│   ├── APP_OVERVIEW.md         <- what the app does, screen by screen
│   ├── README.md
│   ├── AGENDA.md               <- milestones + status
│   ├── BUGLIST.md
│   ├── DECISIONS.md            <- every design decision + why
│   ├── SCANNING.md             <- how to enable real camera scanning
│   └── ICONS.md                <- how to add custom artwork
└── UR Laundry/                 <- Xcode project
    ├── UR Laundry.xcodeproj
    └── UR Laundry/
        ├── UR_LaundryApp.swift         <- @main; SwiftData modelContainer(Profile)
        ├── ContentView.swift           <- all views (shell, sign-in, overview, sheets, banner)
        ├── LaundryModels.swift         <- Machine/Building/enums + SampleData
        ├── LaundryStore.swift          <- @Observable store: claim/pickup/nudge + tick loop
        ├── LaundryNotifications.swift  <- local notifications + permission status
        ├── Profile.swift               <- SwiftData @Model: display name
        ├── QRScanner.swift             <- MachineQRCode + QRScannerSheet + QRCameraView
        ├── LaundryIcon.swift           <- LaundryIcon enum + LaundryIconView
        └── Assets.xcassets
```

## How to build and run

1. Open `UR Laundry/UR Laundry.xcodeproj` in **Xcode 26.6**.
2. Select the **UR Laundry** scheme and an iOS 26 simulator (e.g., an iPhone).
3. Press **Run** (⌘R).

From the Xcode MCP tooling you can instead use `BuildProject` to compile.

**Sign-in credentials:** username `urstudent`, password `meliora`.

## Requirements

| Item              | Value                                              |
|-------------------|----------------------------------------------------|
| Xcode             | 26.6                                               |
| iOS deployment    | 26                                                 |
| Language          | Swift (project default concurrency settings)       |
| UI framework      | SwiftUI                                            |

## Simulator needs

- Any **iOS 26 iPhone simulator** — no special setup for the current build.
- **Claiming a machine** in the simulator uses a **DEBUG-only simulate-scan** (swipe a
  free machine → Claim). Real camera QR scanning works on a physical device once the
  `NSCameraUsageDescription` Info.plist key is added (see `docs/SCANNING.md`).
- **Notifications** work in the simulator. On first launch you'll get the permission
  prompt; **Allow** to see cycle reminders and nudges. If denied, the app shows a
  banner with an Open Settings shortcut.

## Persistence

Decided (see [`docs/DECISIONS.md`](DECISIONS.md)):

- **Firebase Firestore** — shared, multi-user data: machine status and nudges, so
  every student sees the same live state.
- **SwiftData** — local/personal data: the display name and personal timers.

SwiftData + CloudKit was considered and ruled out because its sync is private-only
on iOS 26 (one person's devices, not across students).

**Firebase is not yet added — Milestone 8 is deferred.** When it starts it requires
(developer does these in Xcode/console — not done silently): a Firebase project, a
`GoogleService-Info.plist`, the FirebaseFirestore Swift Package, and — for nudge
delivery via **FCM push** — an Apple Push key + the **Push Notifications
capability** and APNs config in Firebase.

## Unknowns (to confirm)

- Whether display names need to be unique between students, and whether a name can
  be edited after it's first set.
- Per-building machine counts/layout and real machine status data. (The real list
  of 32 UR buildings is now in the app; machine data is still fake sample data.)
- The Firebase project/config (project id, `GoogleService-Info.plist`) — not set up
  (Milestone 8 deferred).
- Exact wireframe layouts — live in the CS 211 report images, not yet transcribed.
