//
//  LaundryStore.swift
//  UR Laundry
//
//  Milestone 5a: observable, mutable store for machine state so claims show live.
//  Milestone 6a: drives a per-second countdown and the finished → picked-up lifecycle.
//  Seeded from SampleData for now; swapped for a Firebase-backed source at M8.
//

import Foundation
import Observation

/// Holds the mutable laundry state the UI observes, and ticks running cycles.
@MainActor
@Observable
final class LaundryStore {
    /// How long after a cycle finishes before others may nudge the owner.
    static let gracePeriod: TimeInterval = 5 * 60

    var buildings: [Building]
    /// Current time, refreshed each tick so time-based UI (like nudge eligibility)
    /// updates even when no cycle is actively counting down.
    var now: Date = Date()

    @ObservationIgnored private var tickTask: Task<Void, Never>?

    init(buildings: [Building] = SampleData.buildings) {
        self.buildings = buildings
        startTicking()
    }

    deinit {
        tickTask?.cancel()
    }

    /// Looks up a building by id.
    func building(id: UUID) -> Building? {
        buildings.first { $0.id == id }
    }

    /// Claims a free machine: marks it in use, records the occupant, and starts a
    /// cycle of the given length. The countdown is driven by `tick()`.
    func claim(machineID: UUID, buildingID: UUID, by displayName: String, minutes: Int) {
        guard minutes > 0,
              let bIdx = buildings.firstIndex(where: { $0.id == buildingID }),
              let mIdx = buildings[bIdx].machines.firstIndex(where: { $0.id == machineID })
        else { return }
        let seconds = minutes * 60
        let endDate = Date().addingTimeInterval(TimeInterval(seconds))
        buildings[bIdx].machines[mIdx].status = .inUse
        buildings[bIdx].machines[mIdx].occupantDisplayName = displayName
        buildings[bIdx].machines[mIdx].remainingSeconds = seconds
        buildings[bIdx].machines[mIdx].cycleEndsAt = endDate

        let machine = buildings[bIdx].machines[mIdx]
        LaundryNotifications.schedule(
            machineID: machineID,
            machineLabel: "\(machine.kind.displayName) \(machine.number)",
            buildingName: buildings[bIdx].name,
            endDate: endDate
        )
    }

    /// The owner confirms pickup: returns a finished machine to free.
    func markPickedUp(machineID: UUID, buildingID: UUID) {
        guard let bIdx = buildings.firstIndex(where: { $0.id == buildingID }),
              let mIdx = buildings[bIdx].machines.firstIndex(where: { $0.id == machineID })
        else { return }
        buildings[bIdx].machines[mIdx].status = .free
        buildings[bIdx].machines[mIdx].occupantDisplayName = nil
        buildings[bIdx].machines[mIdx].remainingSeconds = nil
        buildings[bIdx].machines[mIdx].cycleEndsAt = nil
        buildings[bIdx].machines[mIdx].finishedAt = nil

        LaundryNotifications.cancel(machineID: machineID)
    }

    /// True when a finished machine's grace period has elapsed and it may be nudged.
    func isNudgeable(_ machine: Machine) -> Bool {
        guard machine.status == .finished, let finishedAt = machine.finishedAt else { return false }
        return now >= finishedAt.addingTimeInterval(Self.gracePeriod)
    }

    /// Nudges the (mock) owner of a finished, past-grace machine to pick up.
    func nudge(machineID: UUID, buildingID: UUID) {
        guard let bIdx = buildings.firstIndex(where: { $0.id == buildingID }),
              let mIdx = buildings[bIdx].machines.firstIndex(where: { $0.id == machineID })
        else { return }
        let machine = buildings[bIdx].machines[mIdx]
        guard isNudgeable(machine) else { return }
        LaundryNotifications.sendNudge(
            machineLabel: "\(machine.kind.displayName) \(machine.number)",
            buildingName: buildings[bIdx].name,
            occupant: machine.occupantDisplayName
        )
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

    /// Updates remaining time for running cycles and flips finished ones.
    private func tick() {
        let moment = Date()
        now = moment
        for b in buildings.indices {
            for m in buildings[b].machines.indices {
                guard buildings[b].machines[m].status == .inUse,
                      let end = buildings[b].machines[m].cycleEndsAt else { continue }
                if moment >= end {
                    buildings[b].machines[m].status = .finished
                    buildings[b].machines[m].remainingSeconds = nil
                    buildings[b].machines[m].cycleEndsAt = nil
                    buildings[b].machines[m].finishedAt = moment
                } else {
                    buildings[b].machines[m].remainingSeconds =
                        Int(end.timeIntervalSince(moment).rounded(.up))
                }
            }
        }
    }
}
