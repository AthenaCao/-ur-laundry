//
//  LaundryStore.swift
//  UR Laundry
//
//  Milestone 5a: observable, mutable store for machine state so claims show live.
//  Milestone 6a: drives a per-second countdown and the finished → picked-up lifecycle.
//  Milestone 8.5: the server (via LaundryService) is now the source of truth for
//  machine state — the store loads /state on launch, applies live /ws events, and
//  sends claims/pickups/nudges to the server. The local tick only advances the
//  displayed countdown; the server owns the finished transition.
//

import Foundation
import Observation

/// Whether the app is currently in sync with the server.
enum ConnectionState: Sendable, Equatable {
    case connecting
    case connected
    case offline

    /// Short label for the UI.
    var label: String {
        switch self {
        case .connecting: return "Connecting…"
        case .connected: return "Connected"
        case .offline: return "Offline"
        }
    }
}

/// Holds the mutable laundry state the UI observes, syncs it with the server, and
/// ticks the displayed countdown.
@MainActor
@Observable
final class LaundryStore {
    /// How long after a cycle finishes before others may nudge the owner.
    static let gracePeriod: TimeInterval = 5 * 60

    var buildings: [Building]
    /// Current time, refreshed each tick so time-based UI (like nudge eligibility)
    /// updates even when no cycle is actively counting down.
    var now: Date = Date()
    /// Display name of the signed-in user, set by the UI. Used to decide whether an
    /// incoming `nudge` event is aimed at this device's user.
    var currentUserDisplayName: String?
    /// Set when a server action fails; the UI shows it and clears it.
    var lastErrorMessage: String?
    /// Live connection status, surfaced to the UI as a banner (step 8.6).
    var connectionState: ConnectionState = .connecting

    private var service: LaundryService
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var connectionTask: Task<Void, Never>?

    init(buildings: [Building] = SampleData.buildings,
         service: LaundryService = LaundryService()) {
        self.buildings = buildings
        self.service = service
        startTicking()
    }

    deinit {
        tickTask?.cancel()
        connectionTask?.cancel()
    }

    /// Looks up a building by id.
    func building(id: UUID) -> Building? {
        buildings.first { $0.id == id }
    }

    // MARK: - Server connection

    /// Loads the current state from the server, then listens for live updates,
    /// reconnecting automatically (with backoff) whenever the connection drops.
    /// Idempotent: calling again cancels the previous connection and restarts.
    /// While offline the last-known state is kept and `connectionState` is `.offline`.
    func connect() {
        connectionTask?.cancel()
        connectionTask = Task { [weak self] in
            guard let self else { return }
            var backoffSeconds = 1.0
            while !Task.isCancelled {
                self.connectionState = .connecting
                do {
                    let snapshot = try await self.service.fetchState()
                    self.applySnapshot(snapshot)
                } catch {
                    // Couldn't reach the server: stay on last-known state and retry.
                    self.connectionState = .offline
                    try? await Task.sleep(for: .seconds(backoffSeconds))
                    backoffSeconds = min(backoffSeconds * 2, 30)
                    continue
                }
                // Connected: stream live events until the socket closes or errors.
                self.connectionState = .connected
                backoffSeconds = 1.0
                do {
                    for try await event in self.service.events() {
                        self.apply(event)
                    }
                } catch {
                    // Socket errored; fall through to reconnect.
                }
                if Task.isCancelled { break }
                // Socket closed/dropped — mark offline and reconnect shortly.
                self.connectionState = .offline
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// Points the app at a new server address, persists it, and reconnects.
    func updateServerURL(_ urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), !trimmed.isEmpty else {
            lastErrorMessage = "That server address isn't a valid URL."
            return
        }
        ServerSettings.baseURLString = trimmed
        service = LaundryService(baseURL: url)
        connect()
    }

    /// Applies one live event from the server.
    private func apply(_ event: LaundryEvent) {
        switch event {
        case .snapshot(let buildings):
            applySnapshot(buildings)
        case .machineUpdated(let building, let machine):
            applyMachineUpdate(building: building, machine: machine)
        case .nudge(let building, let kind, let number, let occupant):
            // Only notify if this device's user is the one being nudged.
            guard let occupant, occupant == currentUserDisplayName else { return }
            LaundryNotifications.sendNudge(
                machineLabel: "\(kind.displayName) \(number)",
                buildingName: building,
                occupant: occupant)
        }
    }

    /// Merges a full snapshot into `buildings`, preserving existing ids so SwiftUI
    /// identity (and the id the UI navigates by) stays stable across updates.
    private func applySnapshot(_ dtos: [BuildingDTO]) {
        for dto in dtos {
            if let bIdx = buildings.firstIndex(where: { $0.name == dto.name }) {
                for machine in dto.machines { updateMachine(bIdx: bIdx, from: machine) }
            } else {
                buildings.append(Building(name: dto.name, machines: dto.machines.map(makeMachine)))
            }
        }
    }

    /// Merges a single machine update into `buildings`.
    private func applyMachineUpdate(building: String, machine: MachineDTO) {
        guard let bIdx = buildings.firstIndex(where: { $0.name == building }) else { return }
        updateMachine(bIdx: bIdx, from: machine)
    }

    /// Updates an existing machine in place (keeping its id), or appends it.
    private func updateMachine(bIdx: Int, from dto: MachineDTO) {
        if let mIdx = buildings[bIdx].machines.firstIndex(
            where: { $0.kind == dto.kind && $0.number == dto.number }) {
            var machine = buildings[bIdx].machines[mIdx]
            machine.status = dto.status
            machine.occupantDisplayName = dto.occupantDisplayName
            machine.cycleEndsAt = dto.cycleEndsAt
            machine.finishedAt = dto.finishedAt
            machine.remainingSeconds = Self.remaining(for: dto, now: now)
            buildings[bIdx].machines[mIdx] = machine
        } else {
            buildings[bIdx].machines.append(makeMachine(from: dto))
        }
    }

    private func makeMachine(from dto: MachineDTO) -> Machine {
        Machine(number: dto.number, kind: dto.kind, status: dto.status,
                remainingSeconds: Self.remaining(for: dto, now: now),
                occupantDisplayName: dto.occupantDisplayName,
                cycleEndsAt: dto.cycleEndsAt, finishedAt: dto.finishedAt)
    }

    /// Countdown seconds derived from the server's `cycleEndsAt` (the app never
    /// receives `remainingSeconds` over the wire).
    private static func remaining(for dto: MachineDTO, now: Date) -> Int? {
        guard dto.status == .inUse, let end = dto.cycleEndsAt else { return nil }
        return max(0, Int(end.timeIntervalSince(now).rounded(.up)))
    }

    // MARK: - Actions (sent to the server)

    /// Claims a free machine on the server and starts a cycle. On success the
    /// machine reflects the server's result and the owner's reminders are scheduled.
    func claim(machineID: UUID, buildingID: UUID, by displayName: String, minutes: Int) async {
        guard minutes > 0,
              let building = buildings.first(where: { $0.id == buildingID }),
              let machine = building.machines.first(where: { $0.id == machineID })
        else { return }
        do {
            let dto = try await service.claim(
                building: building.name, kind: machine.kind, number: machine.number,
                displayName: displayName, minutes: minutes)
            applyMachineUpdate(building: building.name, machine: dto)
            if let endDate = dto.cycleEndsAt {
                LaundryNotifications.schedule(
                    machineID: machineID,
                    machineLabel: "\(machine.kind.displayName) \(machine.number)",
                    buildingName: building.name,
                    endDate: endDate)
            }
        } catch {
            lastErrorMessage = Self.message(for: error)
        }
    }

    /// Tells the server the owner picked up a finished machine (returns it to free).
    func markPickedUp(machineID: UUID, buildingID: UUID) async {
        guard let building = buildings.first(where: { $0.id == buildingID }),
              let machine = building.machines.first(where: { $0.id == machineID })
        else { return }
        do {
            let dto = try await service.pickup(
                building: building.name, kind: machine.kind, number: machine.number)
            applyMachineUpdate(building: building.name, machine: dto)
            LaundryNotifications.cancel(machineID: machineID)
        } catch {
            lastErrorMessage = Self.message(for: error)
        }
    }

    /// True when a finished machine's grace period has elapsed and it may be nudged.
    func isNudgeable(_ machine: Machine) -> Bool {
        guard machine.status == .finished, let finishedAt = machine.finishedAt else { return false }
        return now >= finishedAt.addingTimeInterval(Self.gracePeriod)
    }

    /// Asks the server to nudge the owner of a finished, past-grace machine. The
    /// owner's device raises the local notification when it receives the event.
    func nudge(machineID: UUID, buildingID: UUID) async {
        guard let building = buildings.first(where: { $0.id == buildingID }),
              let machine = building.machines.first(where: { $0.id == machineID })
        else { return }
        do {
            try await service.nudge(
                building: building.name, kind: machine.kind, number: machine.number,
                fromDisplayName: currentUserDisplayName ?? "Someone")
        } catch {
            lastErrorMessage = Self.message(for: error)
        }
    }

    /// A user-facing message for a failed server action.
    private static func message(for error: Error) -> String {
        guard let error = error as? LaundryServiceError else {
            return "Couldn't reach the laundry server. Is it running?"
        }
        switch error {
        case .server(_, let detail): return detail
        case .invalidURL: return "The laundry server address is invalid."
        case .notHTTP: return "The laundry server sent an unexpected response."
        case .unknownEvent: return "The laundry server sent an unexpected event."
        }
    }

    // MARK: - Countdown

    private func startTicking() {
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.tick()
            }
        }
    }

    /// Advances `now` and re-derives the displayed remaining time for running
    /// cycles. The server owns the inUse → finished transition (and broadcasts it),
    /// so the tick no longer flips machines itself.
    private func tick() {
        let moment = Date()
        now = moment
        for b in buildings.indices {
            for m in buildings[b].machines.indices {
                guard buildings[b].machines[m].status == .inUse,
                      let end = buildings[b].machines[m].cycleEndsAt else { continue }
                buildings[b].machines[m].remainingSeconds =
                    max(0, Int(end.timeIntervalSince(moment).rounded(.up)))
            }
        }
    }
}
