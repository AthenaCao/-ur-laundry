"""In-memory canonical laundry state for the UR Laundry server.

This mirrors the app's `SampleData`: the same 32 real UR buildings, each with
4 washers and 4 dryers. This module is the single source of truth the server
serves and (in later steps) mutates and ticks.

Machine identity is the stable triple **(building name, kind, number)** — the
same key the app's QR codes use (`urlaundry:<building>:<kind>:<number>`). We do
*not* use per-launch UUIDs here, so ids survive restarts and match across the
app and server.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Optional

# Real UR building names. MUST stay in sync with SampleData.buildingNames in the
# app (UR Laundry/UR Laundry/LaundryModels.swift).
BUILDING_NAMES = [
    "Burton", "Crosby", "Gilbert", "Hoeing", "Lovejoy", "Tiernan",
    "Susan B. Anthony", "Genesee", "Alpha Delta Phi", "Delta Kappa Epsilon",
    "Douglass Leadership House", "Drama House", "Psi Upsilon",
    "Sigma Alpha Mu", "Sigma Chi", "Sigma Phi Epsilon", "Theta Chi",
    "Anderson", "O'Brien", "Wilder", "deKiewiet", "Maisonettes", "Valentine",
    "Chambers", "Fairchild", "Gale", "Kendrick", "Munro", "Slater",
    "Riverview Buildings A-D", "Riverview Building E", "Brooks Crossing",
]

WASHERS_PER_BUILDING = 4
DRYERS_PER_BUILDING = 4

# How long after a cycle finishes before others may nudge the owner. Must match
# `LaundryStore.gracePeriod` in the app (5 minutes).
GRACE_PERIOD_SECONDS = 5 * 60


def now() -> datetime:
    """Current time, timezone-aware (UTC) so `iso()` emits an offset the app's
    `ISO8601DateFormatter` can parse."""
    return datetime.now(timezone.utc)


def iso(dt: Optional[datetime]) -> Optional[str]:
    """ISO-8601 string (no fractional seconds) that Swift's ISO8601DateFormatter
    parses out of the box, or None."""
    if dt is None:
        return None
    return dt.replace(microsecond=0).isoformat()


@dataclass
class Machine:
    """One washer or dryer. `status` is one of free | inUse | finished."""

    kind: str  # "washer" | "dryer"
    number: int
    status: str = "free"
    occupant_display_name: Optional[str] = None
    cycle_ends_at: Optional[datetime] = None
    finished_at: Optional[datetime] = None

    def to_dict(self) -> dict:
        return {
            "kind": self.kind,
            "number": self.number,
            "status": self.status,
            "occupantDisplayName": self.occupant_display_name,
            "cycleEndsAt": iso(self.cycle_ends_at),
            "finishedAt": iso(self.finished_at),
        }


@dataclass
class Building:
    name: str
    machines: "list[Machine]"

    def to_dict(self) -> dict:
        return {"name": self.name, "machines": [m.to_dict() for m in self.machines]}


def _seed_buildings() -> "list[Building]":
    """Every building seeded all-free, mirroring the app's catalog."""
    buildings = []
    for name in BUILDING_NAMES:
        machines = [Machine("washer", n) for n in range(1, WASHERS_PER_BUILDING + 1)]
        machines += [Machine("dryer", n) for n in range(1, DRYERS_PER_BUILDING + 1)]
        buildings.append(Building(name, machines))
    return buildings


class LaundryState:
    """The server's single in-memory source of truth."""

    def __init__(self) -> None:
        self.buildings = _seed_buildings()

    def find(self, building: str, kind: str, number: int) -> Optional[Machine]:
        for b in self.buildings:
            if b.name == building:
                for m in b.machines:
                    if m.kind == kind and m.number == number:
                        return m
        return None

    def snapshot(self) -> dict:
        """Full state as sent by GET /state and on WebSocket connect."""
        return {"buildings": [b.to_dict() for b in self.buildings]}

    # MARK: - Mutations
    #
    # Each returns `(machine, error)`: on success `error` is None; on failure
    # `machine` is None and `error` is a `(status_code, detail)` tuple the route
    # turns into an HTTP error. Mirrors the app's `LaundryStore` semantics.

    def claim(
        self, building: str, kind: str, number: int, display_name: str, minutes: int
    ) -> "tuple[Optional[Machine], Optional[tuple[int, str]]]":
        """Claim a free machine and start a `minutes`-long cycle."""
        if minutes <= 0:
            return None, (400, "minutes must be positive")
        m = self.find(building, kind, number)
        if m is None:
            return None, (404, "machine not found")
        if m.status != "free":
            return None, (409, "machine is not free")
        m.status = "inUse"
        m.occupant_display_name = display_name
        m.cycle_ends_at = now() + timedelta(minutes=minutes)
        m.finished_at = None
        return m, None

    def pickup(
        self, building: str, kind: str, number: int
    ) -> "tuple[Optional[Machine], Optional[tuple[int, str]]]":
        """Owner confirms pickup: return a non-free machine to `free`."""
        m = self.find(building, kind, number)
        if m is None:
            return None, (404, "machine not found")
        if m.status == "free":
            return None, (409, "machine is already free")
        m.status = "free"
        m.occupant_display_name = None
        m.cycle_ends_at = None
        m.finished_at = None
        return m, None

    def nudge(
        self, building: str, kind: str, number: int
    ) -> "tuple[Optional[Machine], Optional[tuple[int, str]]]":
        """Validate that a finished machine is past its grace period (nudgeable).
        Does not mutate state — the caller emits the nudge event."""
        m = self.find(building, kind, number)
        if m is None:
            return None, (404, "machine not found")
        if m.status != "finished" or m.finished_at is None:
            return None, (409, "machine is not finished")
        if now() < m.finished_at + timedelta(seconds=GRACE_PERIOD_SECONDS):
            return None, (409, "machine is still within the grace period")
        return m, None

    def tick(self) -> "list[tuple[str, Machine]]":
        """Flip any `inUse` machine whose cycle has ended to `finished`. Returns
        the `(building_name, machine)` pairs that changed so callers can broadcast
        them (WebSocket broadcast arrives in step 8.3)."""
        moment = now()
        changed: "list[tuple[str, Machine]]" = []
        for b in self.buildings:
            for m in b.machines:
                if m.status == "inUse" and m.cycle_ends_at is not None and moment >= m.cycle_ends_at:
                    m.status = "finished"
                    m.cycle_ends_at = None
                    m.finished_at = moment
                    changed.append((b.name, m))
        return changed


# Module-level singleton shared by the app.
state = LaundryState()
