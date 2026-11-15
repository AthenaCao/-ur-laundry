# UR Laundry — Milestones

Each milestone has a single **"done when"** test. We move to the next milestone
only after the current one passes. Keep steps small (see `AGENTS.md`).

| # | Milestone | Done when |
|---|-----------|-----------|
| 0 | **Baseline builds** | The template project builds and runs on an iOS 26 simulator and shows the default screen. |
| 1 | **App shell & navigation** | You can launch the app and navigate between placeholder screens: Sign In → Building Selection → Machine Overview. |
| 2 | **Data model** | `Machine`, `LaundryRoom`/`Building`, and status enum (free / in use / finished) exist and compile, with sample data visible in a SwiftUI preview. |
| 3 | **Building selection** | Selecting a building from a list opens that building's Machine Overview populated from sample data. |
| 4 | **Machine overview** | The overview shows each machine's status and, for in-use machines, time remaining, driven by the data model. |
| 5 | **QR scan / claim** | Scanning (or a simulator stub) a machine flips its status to "IN USE" and the overview reflects it. |
| 6 | **Timer + local notifications** | Starting a cycle shows a live countdown and fires a local notification 5 minutes before and at zero. |
| 7 | **Nudge** | From a finished machine, a nudge action produces a notification to the (mock) owner. |
| 8 | **Shared backend** | Two devices/sessions see each other's machine status and nudges through a shared backend. |
| 9 | **Auth** | A user signs in before reaching building selection; unauthenticated users cannot proceed. |
| 10 | **Permissions & polish** | Camera and notification permission prompts appear with correct usage strings and the app handles denial gracefully. |

> Milestones 8–10 depend on decisions still open (backend, auth). Record those
> choices in `docs/DECISIONS.md` before starting them.
