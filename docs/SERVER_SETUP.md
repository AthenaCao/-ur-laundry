# SERVER_SETUP — the UR Laundry backend

How the server was set up and how to run it. This is the "do this to get the
backend running" doc for Milestone 8. The API it exposes is documented separately
in [`SERVER_API.md`](SERVER_API.md).

## What the server is

A small **Python + FastAPI** service (with `uvicorn` as the ASGI server and the
`websockets` library for live updates) that holds the **shared** machine state all
students see: which washers/dryers are free / in use / finished, who claimed them,
and nudges. It replaces the originally-planned Firebase backend (see
`DECISIONS.md`, 2026-12-01). It is **in-memory** for now — state resets when the
server restarts; a database can come later.

Everything lives in the repo's **`server/`** directory:

| File | Purpose |
|------|---------|
| `server/app.py` | FastAPI app and routes |
| `server/state.py` | In-memory source of truth; the 32-building catalog mirroring the app's `SampleData` |
| `server/requirements.txt` | Python dependencies (`fastapi`, `uvicorn[standard]`) |

## Prerequisites

- **Python 3.9+** (verified against the macOS/Xcode Python 3.9.6). Check with
  `python3 --version`.

## One-time setup — ▶ YOU run these

From the repo root:

```sh
cd server
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

This creates an isolated virtual environment in `server/.venv/` and installs the
dependencies into it. You only do this once (re-run `pip install` if
`requirements.txt` changes).

## Running the server — ▶ YOU run these

From the `server/` directory, with the venv active (`source .venv/bin/activate`):

```sh
uvicorn app:app --reload --host 0.0.0.0 --port 8000
```

- `--reload` restarts on file changes (handy while we build it out).
- `--host 0.0.0.0` lets a physical iPhone on the same Wi-Fi reach it; the iOS
  **simulator** can use `http://localhost:8000` directly.
- Leave this running in its own terminal tab.

## Verify it works

With the server running, in another terminal:

```sh
curl http://localhost:8000/health
# -> {"ok":true}

curl http://localhost:8000/state
# -> {"buildings":[{"name":"Burton","machines":[{"kind":"washer","number":1,"status":"free", ...}]}, ...]}
```

Or open <http://localhost:8000/state> in a browser. FastAPI also serves
interactive docs at <http://localhost:8000/docs>.

## Build log (what was done, newest first)

- **2026-12-06 — Step 8.3 (`/ws` WebSocket + live broadcast).** Added a
  `ConnectionManager` and `WS /ws` endpoint to `app.py`: on connect it sends a
  `snapshot` event, then holds the connection open. `claim` / `pickup` broadcast
  `machineUpdated`, `nudge` broadcasts `nudge`, and the finishing tick broadcasts a
  `machineUpdated` for every machine it flips — so all connected clients converge
  without polling. Broadcasting lives in the async `app.py` layer; `state.py` stays
  a pure in-memory model. Event shapes are documented in `SERVER_API.md`.
- **2026-12-06 — Step 8.2 (`/claim`, `/pickup`, `/nudge` + finishing tick).** Added
  the three write endpoints to `app.py` (Pydantic bodies; `async` handlers so they
  share the event loop with the tick and never race the in-memory state) and the
  matching `claim` / `pickup` / `nudge` / `tick` methods to `state.py`. Timestamps
  are now timezone-aware (UTC) so `cycleEndsAt` / `finishedAt` carry an offset the
  app's `ISO8601DateFormatter` parses. A 1-second lifespan task runs `state.tick()`,
  flipping `inUse` → `finished` when a cycle ends (so `GET /state` converges without
  polling). `GRACE_PERIOD_SECONDS = 300` mirrors the app's `LaundryStore.gracePeriod`.
  No WebSocket yet (broadcast is step 8.3); the endpoints return the updated machine.
- **2026-12-01 — Step 8.1 (scaffold + `GET /state`).** Created `server/` with
  `app.py`, `state.py`, and `requirements.txt`. `state.py` seeds the same 32 UR
  buildings as the app (`SampleData`), each with 4 washers + 4 dryers, all `free`.
  Exposed `GET /health` and `GET /state`. Machine identity is the stable triple
  `(building, kind, number)` — matching the app's QR-code format — rather than the
  app's per-launch UUIDs.
