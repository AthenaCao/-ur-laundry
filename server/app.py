"""UR Laundry server — FastAPI app.

Serves and mutates the canonical machine state over REST.
  GET  /health  -> liveness probe
  GET  /state   -> full snapshot of every building and machine
  POST /claim   -> claim a free machine and start a cycle
  POST /pickup  -> owner confirms pickup; machine returns to free
  POST /nudge   -> nudge the owner of a finished, past-grace machine
  WS   /ws      -> snapshot on connect, then live machineUpdated / nudge events

A one-second background tick flips `inUse` machines to `finished` when their
cycle ends, so GET /state converges without the app polling and connected
WebSocket clients receive the change.

See docs/SERVER_API.md for the contract and docs/SERVER_SETUP.md for how to run
this.

Run from the `server/` directory:
    uvicorn app:app --reload --host 0.0.0.0 --port 8000
"""

import asyncio
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, WebSocket, WebSocketDisconnect
from pydantic import BaseModel

from state import Machine, state


# ---- Request bodies ---------------------------------------------------------

class ClaimBody(BaseModel):
    building: str
    kind: str  # "washer" | "dryer"
    number: int
    displayName: str
    minutes: int


class MachineRef(BaseModel):
    """Identifies a machine by its stable triple."""

    building: str
    kind: str
    number: int


class NudgeBody(MachineRef):
    fromDisplayName: str


# ---- Live updates (WebSocket) -----------------------------------------------

class ConnectionManager:
    """Tracks connected `/ws` clients and fans out events to all of them."""

    def __init__(self) -> None:
        self.active: "set[WebSocket]" = set()

    async def connect(self, ws: WebSocket) -> None:
        await ws.accept()
        self.active.add(ws)

    def disconnect(self, ws: WebSocket) -> None:
        self.active.discard(ws)

    async def broadcast(self, message: dict) -> None:
        """Send `message` to every client; drop any that error out."""
        for ws in list(self.active):
            try:
                await ws.send_json(message)
            except Exception:
                self.active.discard(ws)


manager = ConnectionManager()


# Event builders — the exact shapes in docs/SERVER_API.md.

def snapshot_event() -> dict:
    return {"type": "snapshot", **state.snapshot()}


def machine_updated_event(building: str, machine: Machine) -> dict:
    return {"type": "machineUpdated", "building": building, "machine": machine.to_dict()}


def nudge_event(building: str, machine: Machine) -> dict:
    return {
        "type": "nudge",
        "building": building,
        "kind": machine.kind,
        "number": machine.number,
        "occupant": machine.occupant_display_name,
    }


# ---- Finishing tick ---------------------------------------------------------

async def _finishing_tick() -> None:
    """Every second, flip any finished-but-still-inUse machine to `finished` and
    broadcast each change. Runs on the event loop alongside the (async) route
    handlers, so it never races their reads/writes of the in-memory state."""
    while True:
        await asyncio.sleep(1)
        for building, machine in state.tick():
            await manager.broadcast(machine_updated_event(building, machine))


@asynccontextmanager
async def lifespan(app: FastAPI):
    task = asyncio.create_task(_finishing_tick())
    try:
        yield
    finally:
        task.cancel()


app = FastAPI(title="UR Laundry Server", version="0.3.0", lifespan=lifespan)


# ---- Routes -----------------------------------------------------------------

@app.get("/health")
def health() -> dict:
    return {"ok": True}


@app.get("/state")
async def get_state() -> dict:
    return state.snapshot()


@app.post("/claim")
async def claim(body: ClaimBody) -> dict:
    machine, error = state.claim(
        body.building, body.kind, body.number, body.displayName, body.minutes
    )
    if error is not None:
        raise HTTPException(status_code=error[0], detail=error[1])
    await manager.broadcast(machine_updated_event(body.building, machine))
    return machine.to_dict()


@app.post("/pickup")
async def pickup(body: MachineRef) -> dict:
    machine, error = state.pickup(body.building, body.kind, body.number)
    if error is not None:
        raise HTTPException(status_code=error[0], detail=error[1])
    await manager.broadcast(machine_updated_event(body.building, machine))
    return machine.to_dict()


@app.post("/nudge")
async def nudge(body: NudgeBody) -> dict:
    machine, error = state.nudge(body.building, body.kind, body.number)
    if error is not None:
        raise HTTPException(status_code=error[0], detail=error[1])
    # Emit a `nudge` event so the owner's device can raise a local notification.
    await manager.broadcast(nudge_event(body.building, machine))
    return {"ok": True, "occupant": machine.occupant_display_name}


# ---- WebSocket --------------------------------------------------------------

@app.websocket("/ws")
async def ws(websocket: WebSocket) -> None:
    await manager.connect(websocket)
    try:
        # First message is a full snapshot so the client starts in sync.
        await websocket.send_json(snapshot_event())
        # The client isn't expected to send anything; this receive loop just
        # keeps the connection open and surfaces the disconnect.
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        manager.disconnect(websocket)
    except Exception:
        manager.disconnect(websocket)
