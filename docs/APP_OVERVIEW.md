# UR Laundry — App Overview

> Crystallized from *CS 211: Group Report (Final)* by the UR Laundry Team. This
> is the single source of truth for **what the
> app does** and **what each screen does**. Where the report describes intent via
> use cases, storyboards, and wireframes (images that are not machine-readable),
> the screen breakdown below is *inferred* from those use cases and is marked
> accordingly. Treat inferred items as proposals to confirm, not settled design.
>
> The *Planned/Stated/Inferred* tags describe **design provenance**, not build
> status. For what's actually **implemented**, see [`AGENDA.md`](AGENDA.md) (status
> column) and [`STATUS.md`](STATUS.md).

---

## 1. What UR Laundry is

UR Laundry is a mobile app for University of Rochester students who live on
campus. It makes dorm laundry **predictable and convenient** by letting students:

- see which washers and dryers are **available** or **in use** from anywhere on
  campus (no wasted trips to the basement),
- **claim** a machine by scanning a QR code on it, which marks it "in use" for
  everyone,
- run a **built-in timer** tied to their chosen wash/dry setting, with
  notifications **5 minutes before** and **when the cycle finishes**, and
- **nudge** another student whose finished laundry is still sitting in a machine.

### The problem it solves

- Dorms have only 5–8 machines for 100–200 students, so machines are often all
  taken when a student walks down to check.
- There is no reliable way to know when a cycle finishes, so clothes get left in
  machines, blocking others.
- The existing "Laundry Alert" app is little-known and requires an ID swipe at the
  machine; most students just use a phone stopwatch, which only helps themselves.

### Conceptual model (the metaphor)

A machine is like a **locker**. Scanning a machine's QR code is "putting your lock
on it" — you've checked it out for your use. When others open the app, they see
which lockers are "locked" (in use) and which are open. When your cycle's timer
ends, the app nudges your phone.

- **Concepts:** machine, timer, user, display name, nudge, grace period, laundry
  room, laundry status.
- **Attributes:** machine number, location, status (free / in use / finished),
  time remaining.
- **Relationships:** a laundry room holds machines; a user scans a QR code to
  claim one; a user may hold **several claimed machines at once**; when a timer
  finishes, the app notifies the owning user.

### Target users

University of Rochester students living on campus, with a focus on
undergraduates, including those on floors without machines who must check other
floors/buildings.

### Core requirements (from the report's Volere shells)

1. **Availability** — Users can view and signal which washers/dryers are
   currently available in their dorm.
   *Fit criterion:* ≥90% of users can identify which machines are available at any
   given moment.
2. **Timer + notifications** — A built-in timer based on the selected laundry
   setting; the app notifies the user 5 minutes before and when the cycle is done.
3. **Nudge** — Users can notify another student to transfer or retrieve their
   laundry from a finished machine.

---

## 2. Screens

> **Status key:** *Inferred* = derived from the report's use cases/storyboard/
> wireframes, not yet confirmed against a visual design. *Stated* = explicitly
> described in the report text.

### 2.1 Sign In — *Implemented (Milestone 9)*

- **Purpose:** The app's entry screen; the user signs in before using the app.
- **What it does:**
  - Shows two fields — **username** and **password** — and a sign-in button
    (button disabled until both are filled).
  - Only the hardcoded pair (`urstudent` / `meliora`) proceeds; any other
    combination shows "Wrong username or password." and stays on this screen.
  - On success, proceeds to **Display Name** (first launch) or **Building
    Selection** (subsequent launches).
  - Backgrounding the app resets sign-in, so the screen reappears on return.
- **Scope decision:** Deliberately simple. The username/password is checked
  against a single **hardcoded** credential pair in code (Option A) — this is just
  a gate, with no sign-up and no per-student accounts. **Not** UR SSO, not Sign in
  with Apple, not a stored account. The storyboard's "Charlie logs into the app"
  and interviewees' request to sign in with credentials motivate having a sign-in
  step; real per-student identity remains a later, separate question (see Known
  Gaps).

### 2.1b Display Name — *Implemented (Milestone 9)*

- **Purpose:** Capture a human-readable name so others can see who's using a
  machine (sign-in is a hardcoded gate and provides no identity).
- **What it does:**
  - On **first launch after sign-in**, shows a "What should we call you?" screen
    before Building Selection.
  - Stores the name **locally in SwiftData**; reuses it on all subsequent launches
    without re-asking.
  - That name is attached to the user's machine claims and nudges.
- **Open:** no uniqueness guarantee between students; editing the name later is TBD.

### 2.2 Building Selection — *Stated (Use Case 1, storyboard)*

- **Purpose:** Pick which dorm building you are in (or want to check).
- **What it does:**
  - Shows the list of UR buildings (32 total — e.g., Burton, Crosby, Gilbert,
    Susan B. Anthony, Wilder, O'Brien, Riverview Buildings A-D, Brooks Crossing).
  - Selecting a building opens that building's laundry room / machine overview.
  - To view a different building, the user returns here and picks another — the
    overview shows **one building at a time**.
- **Why it matters:** Lets students check availability in a chosen building.

### 2.3 Laundry Room / Machine Overview — *Stated (Use Case 1 + 3)*

- **Purpose:** Show every washer and dryer in the **selected building** (one
  building at a time) and its status at a glance.
- **What it does:**
  - Lists (or grids) all machines with status: **free**, **in use**, or
    **finished / awaiting pickup**.
  - For in-use machines, shows **time remaining** (shared from Firebase, so the
    countdown/when-it-frees is visible to everyone, not just the owner).
  - Entry point to **claim** a free machine (go to QR scan) and to **nudge** a
    user whose finished laundry is still in a machine (only after the grace period —
    see §2.8).
- **Flow:** If nothing is free, the user waits and checks again later. If a
  machine is free, they go load it and scan its QR.

### 2.4 QR Scan / Claim Machine — *Implemented (Milestone 5 + 10)*

- **Purpose:** Claim a physical machine by scanning the QR code attached to it.
- **What it does:**
  - Tap **Scan** in the Machine Overview toolbar → opens the camera.
  - Code format: `urlaundry:<building>:<washer|dryer>:<number>` (e.g.
    `urlaundry:Burton:washer:1`). See `docs/SCANNING.md` for test codes.
  - On a valid scan of a **free** machine in the current building, marks it
    **"IN USE"** and opens the Start Cycle sheet. Wrong building, non-free machine,
    or unrecognized code → an error alert.
  - Leads into choosing a duration and starting the timer.
- **Why QR:** Interviewees preferred scanning a code over the existing app's ID
  swipe — it's faster and needs no extra hardware interaction.
- **Camera setup:** Real scanning requires `NSCameraUsageDescription` added in Xcode
  (manual step — see `docs/SCANNING.md`). The scanner handles all permission states
  gracefully with `ContentUnavailableView`.
- **Simulate scan:** Because the iOS simulator has no camera, in **DEBUG builds**
  you can swipe a free machine and tap **Claim** to simulate a scan without the
  camera. Compiled out of Release.

### 2.5 Setting & Timer — *Stated (Use Case 2)*

- **Purpose:** Track the exact remaining time of the running cycle and remind the
  user in time.
- **What it does:**
  - User **enters the cycle duration in minutes** (a custom value each time — no
    preset settings table).
  - User starts a timer for the cycle; the screen shows a **countdown** to
    completion.
  - The remaining time is **written to Firebase** so other students see the live
    countdown on the machine.
  - The app sends a notification **5 minutes before** the cycle ends and another
    **when it reaches zero** ("finished"). When it finishes, the machine enters the
    **finished** state and the **5-minute grace period** begins (see §2.8).
- **Why it matters:** Machine run time varies with load size, so a phone
  stopwatch is often wrong; this ties the reminder to the chosen setting.

### 2.6 Nudge — *Stated (Use Case 3)* — likely an action, not a standalone screen

- **Purpose:** Prompt a student to come retrieve laundry that's done but still in
  the machine.
- **What it does:**
  - From a **finished** machine whose **5-minute grace period has elapsed** (see
    §2.8), the user taps a button to **nudge** the occupying student. Nudges are not
    available while a machine is in use or still within the grace period.
  - That student receives a notification reminding them their cycle is done and
    someone wants the machine.
- **Why it matters:** Unattended finished laundry is the biggest source of
  conflict; the nudge replaces physically moving someone's clothes.

### 2.7 Notifications (system-level, not a screen)

Push notifications are the delivery mechanism for: 5-minutes-before, cycle-done,
and incoming nudges. Requires notification permission and (per the report) a
shared backend so one user's status/nudge reaches another.

---

## 2.8 Machine status lifecycle (behavior)

Each washer and dryer is an **independent machine** with its own status and timer.
Status moves through:

1. **Free** — available to claim.
2. **In use** — a student has claimed it (scan / simulate-scan) and a cycle timer
   is running. The **remaining time is shared via Firebase**, so every student sees
   the live countdown / when it will be free.
3. **Finished** — the timer hit 0. Clothes are presumably still inside, so the
   machine stays **occupied** (not free) until pickup is confirmed.
4. Back to **Free** — the owner taps **"picked up."**

A **5-minute grace period** runs from the moment the cycle finishes. During the
grace period the owner is expected to collect their laundry and **nudges are not
yet allowed**. After the grace period, a finished-but-uncollected machine becomes
**nudgeable** by other students.

> **Confirmed behavior:** when the grace period ends and the owner still hasn't
> confirmed pickup, the machine **stays occupied** ("finished / awaiting pickup")
> indefinitely — the only change at the 5-minute mark is that other students may now
> **nudge** the owner. The machine returns to "free" **only** when the owner taps
> "picked up." It does **not** auto-free itself.

## 3. Primary user flow (happy path)

1. Open app → **Sign In** (hardcoded gate). First launch also prompts for a
   **display name**, saved locally.
2. **Select building** you're in (or a nearby one).
3. **Machine Overview**: see what's free / in use / finished.
   - Nothing free → wait, check later (or nudge a finished machine's owner).
4. Load a free machine → **Scan its QR** → machine flips to **IN USE**.
5. **Pick a setting** and **start the timer**.
6. Get a notification **5 min before** done, and again **when done**.
7. Collect clothes; machine returns to **free**.

---

## 4. Known gaps / things the report leaves open

- **Persistence (decided — see `docs/DECISIONS.md`):** **Firebase Firestore**
  holds the *shared* state — machine status and nudges — so every student sees the
  same live data. **SwiftData** holds *local/personal* data — the signed-in user
  and personal timers. (SwiftData + CloudKit was ruled out: its sync is
  private-only on iOS 26 and can't share across different students.)
- **Push notifications:** The 5-min and cycle-done reminders are **local
  notifications** (implemented, Milestone 6b). Delivering a nudge to *another*
  student's device is cross-user and will use **Firebase Cloud Messaging (push)** —
  decided — which requires the Push Notifications capability + APNs. This is part of
  the **deferred** Milestone 8; today's nudge is a local notification to the mock
  owner.
- **Sample data:** Buildings and machines are seeded from **fake sample data** for
  now (plausible UR-style buildings and washer/dryer counts), kept behind a clear
  seeding point so it can be swapped for real UR data — or Firebase-sourced data —
  later.
- **Wireframe fidelity:** Exact screen layouts live in wireframe images in the
  PDF that are not readable here. The screen list above is faithful to the use
  cases but should be reconciled with those wireframes.
- **Auth:** Sign-in is a hardcoded gate (see §2.1) — no per-student accounts. Real
  UR SSO / verified-student integration is **not** committed and remains open.
- **Identity for shared state (decided):** Since sign-in is hardcoded, identity
  comes from a **display name the user enters** (first launch, or when first
  claiming a machine), stored locally in SwiftData and attached to machine claims
  and nudges in Firebase so other students see who's using a machine. Still open:
  whether two students can pick the same name (no uniqueness guarantee) and how/if
  a name can be changed later.
- **"Available in X minutes":** The requirement to show *when* an in-use machine
  will be free implies trusting the timer/cycle data; mechanism TBD.
