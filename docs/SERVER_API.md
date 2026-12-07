# SERVER_API — contract between the app and the backend

The HTTP + WebSocket contract for the UR Laundry server (Milestone 8). How to run
the server lives in [`SERVER_SETUP.md`](SERVER_SETUP.md).

Legend: ✅ implemented · ⬜ planned (listed so the app and server agree ahead of
time).

## Identity & conventions

- A machine is identified by the stable triple **`building` (name), `kind`
  (`"washer"` | `"dryer"`), `number` (Int)** — the same key the app's QR codes use
  (`urlaundry:<building>:<kind>:<number>`). No UUIDs cross the wire.
- `status` is one of `"free"`, `"inUse"`, `"finished"`.
- Dates are **ISO-8601 strings** with a timezone offset and no fractional seconds
  (e.g. `2026-12-01T14:30:00-05:00`), parseable by Swift's `ISO8601DateFormatter`.
  `null` when not applicable.
- `remainingSeconds` is **not** sent — the app derives the live countdown locally
  from `cycleEndsAt`, so every device stays time-accurate without server chatter.
- Auth: none yet. The app keeps its hardcoded `urstudent` / `meliora` gate and the
  server trusts the client. A token scheme can be added later.

## Data shapes

**Machine**
```json
{
  "kind": "washer",
  "number": 1,
  "status": "free",
  "occupantDisplayName": null,
  "cycleEndsAt": null,
  "finishedAt": null
}
```

**Snapshot** (GET /state, and the first WebSocket message)
```json
{ "buildings": [ { "name": "Burton", "machines": [ /* Machine, ... */ ] }, ... ] }
```

## REST endpoints

### ✅ `GET /health`
Liveness probe. → `{ "ok": true }`

### ✅ `GET /state`
Full snapshot of every building and machine (shape above).

### ✅ `POST /claim`
Claim a free machine and start a cycle.
Body: `{ "building": "Burton", "kind": "washer", "number": 1, "displayName": "Athena", "minutes": 30 }`
Server sets `status = inUse`, `occupantDisplayName`, `cycleEndsAt = now + minutes`,
then returns the updated **Machine** (and, from step 8.3, broadcasts it). Errors:
`400` minutes not positive · `404` unknown machine · `409` machine isn't free.

### ✅ `POST /pickup`
Owner confirms pickup of a non-free machine.
Body: `{ "building": "Burton", "kind": "washer", "number": 1 }`
Server returns it to `free` (clears occupant/cycle/finished) and returns the updated
**Machine**. Errors: `404` unknown machine · `409` machine is already free.

### ✅ `POST /nudge`
Nudge the owner of a finished, past-grace machine.
Body: `{ "building": "Burton", "kind": "washer", "number": 1, "fromDisplayName": "Kristel" }`
Server validates the machine is finished and its 5-minute grace period has elapsed,
then (from step 8.3) emits a `nudge` event. → `{ "ok": true, "occupant": "Athena" }`.
Errors: `404` unknown machine · `409` not finished · `409` still within grace.
Does not mutate machine state.

## Auth endpoints (Milestone 9 rework)

Accounts live in memory on the server (reset on restart; a few are seeded).
Passwords are hashed (PBKDF2). Login returns a **non-expiring opaque token**; the
app stores it in the Keychain and auto-logs-in on later launches. The token is
**not yet required** on the machine endpoints above.

**Account** (never includes the password/hash)
```json
{ "username": "athena", "displayName": "Athena" }
```

### ⬜ `POST /auth/register`
Create an account and log in.
Body: `{ "username": "athena", "password": "...", "displayName": "Athena" }`
→ `{ "token": "...", "account": { "username": "athena", "displayName": "Athena" } }`
Rejects (409) if the username is taken.

### ⬜ `POST /auth/login`
Body: `{ "username": "athena", "password": "..." }`
→ `{ "token": "...", "account": { ... } }`. Wrong pair → 401.

### ⬜ `GET /auth/me`
Header: `Authorization: Bearer <token>`. Validates the token for auto-login.
→ `{ "account": { "username": "athena", "displayName": "Athena" } }`, or 401 if the
token is unknown (e.g. server restarted).

### ⬜ `POST /auth/logout`
Header: `Authorization: Bearer <token>`. Invalidates the token. → `{ "ok": true }`.

## ✅ WebSocket `/ws`

On connect the server sends a `snapshot` message, then pushes an event on every
state change:

- `{ "type": "snapshot", "buildings": [ ... ] }`
- `{ "type": "machineUpdated", "building": "Burton", "machine": { /* Machine */ } }`
- `{ "type": "nudge", "building": "Burton", "kind": "washer", "number": 1, "occupant": "Kristel" }`

`claim` and `pickup` broadcast `machineUpdated`; `nudge` broadcasts `nudge`. The
server also runs a one-second tick that flips `inUse` machines to `finished` when
`cycleEndsAt` passes (setting `finishedAt`) and broadcasts a `machineUpdated` for
each, so all clients converge without polling. The client isn't required to send
anything; the server ignores inbound messages and just holds the connection open.
