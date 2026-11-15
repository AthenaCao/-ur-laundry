# UR Laundry — App Overview

> Crystallized from *CS 211: Group Report (Final)* by Kristel Alfaro Borbon,
> Athena Cao, and Yifei Zhang. This is the single source of truth for **what the
> app does** and **what each screen does**. Where the report describes intent via
> use cases, storyboards, and wireframes (images that are not machine-readable),
> the screen breakdown below is *inferred* from those use cases and is marked
> accordingly. Treat inferred items as proposals to confirm, not settled design.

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

- **Concepts:** machine, timer, user, nudge, laundry room, laundry status.
- **Attributes:** machine number, location, status (free / in use / finished),
  time remaining.
- **Relationships:** a laundry room holds machines; a user scans a QR code to
  claim one; when the timer finishes, the app notifies the user.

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

### 2.1 Sign In — *Inferred (from Use Case 1 + interviews)*

- **Purpose:** Authenticate the student, ideally with University of Rochester
  credentials (requested by interviewees).
- **What it does:** User signs in; on success they proceed to building selection.
- **Open question:** Whether sign-in uses real UR SSO or a stub for the prototype.

### 2.2 Building Selection — *Stated (Use Case 1, storyboard)*

- **Purpose:** Pick which dorm building you are in (or want to check).
- **What it does:**
  - Shows a list of buildings (e.g., Wilder, Crosby, Riverview, Anderson).
  - Selecting a building opens that building's laundry room / machine overview.
- **Why it matters:** Lets students check availability in a nearby building, not
  just their own floor.

### 2.3 Laundry Room / Machine Overview — *Stated (Use Case 1 + 3)*

- **Purpose:** Show every washer and dryer in the selected building and its
  status at a glance.
- **What it does:**
  - Lists/【grids】 all machines with status: **free**, **in use**, or
    **finished / awaiting pickup**.
  - For in-use machines, shows **time remaining** (or when it will be free).
  - Entry point to **claim** a free machine (go to QR scan) and to **nudge** a
    user whose finished laundry is still in a machine.
- **Flow:** If nothing is free, the user waits and checks again later. If a
  machine is free, they go load it and scan its QR.

### 2.4 QR Scan / Claim Machine — *Stated (Use Case 1 + 2)*

- **Purpose:** Claim a physical machine by scanning the QR code attached to it.
- **What it does:**
  - Opens the camera to scan the machine's QR code.
  - On a valid scan, marks that machine **"IN USE"** so everyone sees it's taken.
  - Leads into choosing a setting and starting the timer.
- **Why QR:** Interviewees preferred scanning a code over the existing app's ID
  swipe — it's faster and needs no extra hardware interaction.

### 2.5 Setting & Timer — *Stated (Use Case 2)*

- **Purpose:** Track the exact remaining time of the running cycle and remind the
  user in time.
- **What it does:**
  - User selects a **setting** (wash, dry, delicate, etc.), optionally with
    pre-saved durations.
  - User starts a timer for the cycle; the screen shows a **countdown** to
    completion.
  - The app sends a notification **5 minutes before** the cycle ends and another
    **when it reaches zero** ("finished").
- **Why it matters:** Machine run time varies with load size, so a phone
  stopwatch is often wrong; this ties the reminder to the chosen setting.

### 2.6 Nudge — *Stated (Use Case 3)* — likely an action, not a standalone screen

- **Purpose:** Prompt a student to come retrieve laundry that's done but still in
  the machine.
- **What it does:**
  - From a **finished** machine in the overview, the user taps a button to
    **nudge** the occupying student.
  - That student receives a notification reminding them their cycle is done and
    someone wants the machine.
- **Why it matters:** Unattended finished laundry is the biggest source of
  conflict; the nudge replaces physically moving someone's clothes.

### 2.7 Notifications (system-level, not a screen)

Push notifications are the delivery mechanism for: 5-minutes-before, cycle-done,
and incoming nudges. Requires notification permission and (per the report) a
shared backend so one user's status/nudge reaches another.

---

## 3. Primary user flow (happy path)

1. Open app → **Sign In**.
2. **Select building** you're in (or a nearby one).
3. **Machine Overview**: see what's free / in use / finished.
   - Nothing free → wait, check later (or nudge a finished machine's owner).
4. Load a free machine → **Scan its QR** → machine flips to **IN USE**.
5. **Pick a setting** and **start the timer**.
6. Get a notification **5 min before** done, and again **when done**.
7. Collect clothes; machine returns to **free**.

---

## 4. Known gaps / things the report leaves open

- **Backend:** The report names "a shared backend database" and "push
  notifications" as proposed technologies but does not specify them. Cross-user
  status and nudges require this; not yet designed.
- **Wireframe fidelity:** Exact screen layouts live in wireframe images in the
  PDF that are not readable here. The screen list above is faithful to the use
  cases but should be reconciled with those wireframes.
- **Auth:** "Sign in with UR credentials" is a user request, not a committed
  design.
- **"Available in X minutes":** The requirement to show *when* an in-use machine
  will be free implies trusting the timer/cycle data; mechanism TBD.
