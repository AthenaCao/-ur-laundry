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
| 8 | **Shared machine status (custom server)** | ✅ | Two devices signed in see each other's machine status live and nudges arrive, backed by a **custom Python + FastAPI server** (`server/`) over HTTP + a WebSocket. Sub-steps: 8.1 server scaffold + `GET /state` ✅ · 8.2 `POST /claim` `/pickup` `/nudge` + finishing tick ✅ · 8.3 `/ws` broadcast ✅ · 8.4 app `LaundryService` networking ✅ · 8.5 wire `LaundryStore` to the server ✅ · 8.6 server-URL config / reconnect / offline fallback ✅. See `docs/SERVER_API.md` and `docs/SERVER_SETUP.md`. (Was Firebase — see `DECISIONS.md` 2026-12-01.) |
| 9 | **Accounts & persistent session (server)** | ◐ | _Reworked from the hardcoded gate (see `DECISIONS.md` 2026-12-01)._ The server stores accounts (username, hashed password, display name); the app can **log in** or **self-register**, plus a few **seeded** accounts exist. Login returns a **non-expiring token** saved in the **Keychain**; on later launches the app **auto-logs-in** by validating the token. Backgrounding no longer signs out; an explicit **Log out** clears the session. The display name is **part of the account** (set at sign-up), replacing the old first-launch SwiftData prompt. Sub-steps: 9.1 server auth (`/auth/register`,`/auth/login`,`/auth/me`,`/auth/logout`) + seeded accounts ⬜ · 9.2 app auth networking ⬜ · 9.3 Keychain session + auto-login ⬜ · 9.4 Sign-in/Register UI, remove background sign-out, Log out ⬜ · 9.5 use account display name for claims/nudges ⬜. _Done-when (original, still true):_ a sign-in screen appears first; valid credentials reach Building Selection, a wrong pair shows an error, and without signing in the user cannot proceed. |
| 10 | **Permissions & polish** | ◐ | Notification permission is requested (M6b) and denial is handled gracefully (a banner with an Open Settings button). Camera scanning code is built (`QRScannerSheet` / `QRCameraView`) and handles all permission states; the `NSCameraUsageDescription` Info.plist key must be added manually in Xcode (see `docs/SCANNING.md`) to unlock it on a real device. Push permission is part of the deferred M8/FCM work. |

> Persistence is decided (see `docs/DECISIONS.md`): a **custom FastAPI server**
> (`server/`) for shared machine status/nudges, **SwiftData** for local/personal
> data. Milestones 2–7 build the UI against local sample data; Milestone 8 wires in
> the server for the shared layer. (Shared state was going to be Firebase; the
> 2026-12-01 decision switched it to the custom server.)
