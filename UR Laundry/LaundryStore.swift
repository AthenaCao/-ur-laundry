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
    var buildings: [Building]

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
        buildings[bIdx].machines[mIdx].status = .inUse
        buildings[bIdx].machines[mIdx].occupantDisplayName = displayName
        buildings[bIdx].machines[mIdx].remainingSeconds = seconds
        buildings[bIdx].machines[mIdx].cycleEndsAt = Date().addingTimeInterval(TimeInterval(seconds))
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
        let now = Date()
        for b in buildings.indices {
            for m in buildings[b].machines.indices {
                guard buildings[b].machines[m].status == .inUse,
                      let end = buildings[b].machines[m].cycleEndsAt else { continue }
                if now >= end {
                    buildings[b].machines[m].status = .finished
                    buildings[b].machines[m].remainingSeconds = nil
                    buildings[b].machines[m].cycleEndsAt = nil
                } else {
                    buildings[b].machines[m].remainingSeconds =
                        Int(end.timeIntervalSince(now).rounded(.up))
                }
            }
        }
    }
}
