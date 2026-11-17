# UR Laundry — Milestones

Each milestone has a single **"done when"** test. We move to the next milestone
only after the current one passes. Keep steps small (see `AGENTS.md`).

**Status legend:** ✅ done · ◐ partial · ⏸ deferred · ⬜ not started.
Current progress and how to resume live in [`STATUS.md`](STATUS.md).

| # | Milestone | Status | Done when |
|---|-----------|--------|-----------|
| 0 | **Baseline builds** | ✅ | The template project builds and runs on an iOS 26 simulator and shows the default screen. |
| 1 | **App shell & navigation** | ✅ | You can launch the app and navigate between placeholder screens: Sign In → Building Selection → Machine Overview. |
| 2 | **Data model** | ✅ | `Machine`, `LaundryRoom`/`Building`, and a status enum (free / in use / finished) exist and compile, backed by local sample data for now, visible in a SwiftUI preview. (Shared machine state moves to Firebase at M8; personal data uses SwiftData at M6/M9.) |
| 3 | **Building selection** | ✅ | Selecting a building from a list opens that building's Machine Overview (one building at a time) populated from sample data; going back lets you pick another. |
| 4 | **Machine overview** | ✅ | The overview shows each machine's status (free / in use / finished) and, for in-use machines, time remaining, driven by the data model. Washers and dryers appear as independent machines. |
| 5 | **QR scan / claim** | ✅ | Scanning (or the **simulate-scan** path) a machine flips its status to "IN USE" and the overview reflects it. If no display name is set yet, the user is prompted for one (stored in SwiftData) and it is attached to the claim. |
| 6 | **Timer + lifecycle + notifications** | ✅ | The user enters a duration in minutes; starting a cycle shows a live countdown and fires a local notification 5 minutes before and at zero; at zero the machine becomes "finished" and returns to "free" only when the owner taps "picked up." A user can run multiple machines at once. |
| 7 | **Nudge (with grace period)** | ✅ | A finished machine becomes nudgeable only after its 5-minute grace period; a nudge then produces a notification to the (mock) owner. Nudges are blocked while in use or within the grace period. |
| 8 | **Shared machine status (Firebase)** | ⏸ | Two devices signed in as different users see each other's machine status and nudges update live, backed by Firebase Firestore; nudges delivered via **FCM push**. Requires manual setup first: Firebase project, `GoogleService-Info.plist`, FirebaseFirestore package, and the Push Notifications capability/APNs. |
| 9 | **Sign in (hardcoded gate)** | ✅ | A sign-in screen with username and password fields appears first; entering the one hardcoded credential pair (`urstudent` / `meliora`) reaches Building Selection, a wrong pair shows "Wrong username or password.", and without signing in the user cannot proceed. First launch after sign-in captures a display name (stored in SwiftData). Backgrounding the app resets sign-in. |
| 10 | **Permissions & polish** | ◐ | Notification permission is requested (M6b) and denial is handled gracefully (a banner with an Open Settings button). Camera scanning code is built (`QRScannerSheet` / `QRCameraView`) and handles all permission states; the `NSCameraUsageDescription` Info.plist key must be added manually in Xcode (see `docs/SCANNING.md`) to unlock it on a real device. Push permission is part of the deferred M8/FCM work. |

> Persistence is decided (see `docs/DECISIONS.md`): **Firebase Firestore** for
> shared machine status/nudges, **SwiftData** for local/personal data. Milestones
> 2–7 build the UI against local sample data; Milestone 8 wires in Firebase for the
> shared layer. Adding the Firebase SDK is an Xcode package/config change the
> developer makes (see `AGENTS.md`) — it won't be done silently.
