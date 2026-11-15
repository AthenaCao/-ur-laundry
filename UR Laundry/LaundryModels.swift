//
//  LaundryModels.swift
//  UR Laundry
//
//  Milestone 2: core data model + local sample data.
//  These are plain value types for now. Machine/Building status is shared state
//  that moves to Firebase in Milestone 8; personal data (timers, display name)
//  uses SwiftData starting in Milestone 6/9.
//

import Foundation
import SwiftUI

/// Whether a machine washes or dries. Washers and dryers are independent machines.
enum MachineKind: String, CaseIterable, Codable, Sendable {
    case washer
    case dryer

    var displayName: String {
        switch self {
        case .washer: return "Washer"
        case .dryer: return "Dryer"
        }
    }
}

/// Lifecycle status of a machine (see docs/APP_OVERVIEW.md §2.8).
/// free → inUse → finished → free (owner confirms pickup).
enum MachineStatus: String, Codable, Sendable {
    case free
    case inUse
    case finished

    var displayName: String {
        switch self {
        case .free: return "Free"
        case .inUse: return "In Use"
        case .finished: return "Finished"
        }
    }
}

/// A single washer or dryer in a building.
struct Machine: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var number: Int
    var kind: MachineKind
    var status: MachineStatus
    /// Remaining cycle time in seconds; nil when not running. Shared via Firebase later.
    var remainingSeconds: Int?
    /// Display name of the student currently using the machine; nil when free.
    var occupantDisplayName: String?
    /// When the running cycle finishes; nil when not running. Source of truth for
    /// the countdown (remainingSeconds is derived from this each tick).
    var cycleEndsAt: Date?
    /// When the cycle finished; used to compute the nudge grace period. nil unless finished.
    var finishedAt: Date?

    init(
        id: UUID = UUID(),
        number: Int,
        kind: MachineKind,
        status: MachineStatus = .free,
        remainingSeconds: Int? = nil,
        occupantDisplayName: String? = nil,
        cycleEndsAt: Date? = nil,
        finishedAt: Date? = nil
    ) {
        self.id = id
        self.number = number
        self.kind = kind
        self.status = status
        self.remainingSeconds = remainingSeconds
        self.occupantDisplayName = occupantDisplayName
        self.cycleEndsAt = cycleEndsAt
        self.finishedAt = finishedAt
    }
}

/// A building (laundry room) that holds machines.
struct Building: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var name: String
    var machines: [Machine]

    init(id: UUID = UUID(), name: String, machines: [Machine]) {
        self.id = id
        self.name = name
        self.machines = machines
    }
}

/// Local sample data for Milestones 2–7. Swapped for Firebase-sourced data at M8.
enum SampleData {
    /// Real UR building names. Source of truth for BuildingSelectionView.
    static let buildingNames = [
        "Burton", "Crosby", "Gilbert", "Hoeing", "Lovejoy", "Tiernan",
        "Susan B. Anthony", "Genesee", "Alpha Delta Phi", "Delta Kappa Epsilon",
        "Douglass Leadership House", "Drama House", "Psi Upsilon",
        "Sigma Alpha Mu", "Sigma Chi", "Sigma Phi Epsilon", "Theta Chi",
        "Anderson", "O'Brien", "Wilder", "deKiewiet", "Maisonettes", "Valentine",
        "Chambers", "Fairchild", "Gale", "Kendrick", "Munro", "Slater",
        "Riverview Buildings A-D", "Riverview Building E", "Brooks Crossing"
    ]

    /// A sample set of machines: 4 washers and 4 dryers, with a couple non-free
    /// statuses so overviews/previews are interesting. Counts are placeholder.
    static func makeMachines() -> [Machine] {
        var machines: [Machine] = []
        for number in 1...4 {
            machines.append(Machine(number: number, kind: .washer))
        }
        for number in 1...4 {
            machines.append(Machine(number: number, kind: .dryer))
        }
        // Make one washer in use (with a live end time) and one dryer finished.
        machines[1] = Machine(number: 2, kind: .washer, status: .inUse,
                              remainingSeconds: 23 * 60, occupantDisplayName: "Athena",
                              cycleEndsAt: Date().addingTimeInterval(23 * 60))
        // Finished 10 minutes ago, so it is already past the nudge grace period.
        machines[5] = Machine(number: 2, kind: .dryer, status: .finished,
                              occupantDisplayName: "Kristel",
                              finishedAt: Date().addingTimeInterval(-10 * 60))
        return machines
    }

    /// Every building seeded with a sample set of machines.
    static let buildings: [Building] = buildingNames.map { name in
        Building(name: name, machines: makeMachines())
    }
}

#Preview("Sample machines") {
    let building = SampleData.buildings[0]
    return List(building.machines) { machine in
        HStack {
            Text("\(machine.kind.displayName) \(machine.number)")
            Spacer()
            Text(machine.status.displayName)
                .foregroundStyle(.secondary)
        }
    }
}
