//
//  LaundryStore.swift
//  UR Laundry
//
//  Milestone 5a: observable, mutable store for machine state so claims show live.
//  Seeded from SampleData for now; swapped for a Firebase-backed source at M8.
//

import Foundation
import Observation

/// Holds the mutable laundry state the UI observes.
@Observable
final class LaundryStore {
    var buildings: [Building]

    init(buildings: [Building] = SampleData.buildings) {
        self.buildings = buildings
    }

    /// Looks up a building by id.
    func building(id: UUID) -> Building? {
        buildings.first { $0.id == id }
    }

    /// Claims a free machine: marks it in use and records the occupant.
    /// The cycle timer / remaining time is set when the timer starts (Milestone 6).
    func claim(machineID: UUID, buildingID: UUID, by displayName: String) {
        guard let bIdx = buildings.firstIndex(where: { $0.id == buildingID }),
              let mIdx = buildings[bIdx].machines.firstIndex(where: { $0.id == machineID })
        else { return }
        buildings[bIdx].machines[mIdx].status = .inUse
        buildings[bIdx].machines[mIdx].occupantDisplayName = displayName
    }
}
