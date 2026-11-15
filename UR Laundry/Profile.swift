//
//  Profile.swift
//  UR Laundry
//
//  Milestone 5b: the local user's profile, stored on-device via SwiftData.
//  For now just a display name, attached to machine claims (and nudges later)
//  so other students can see who is using a machine.
//

import Foundation
import SwiftData

@Model
final class Profile {
    var displayName: String

    init(displayName: String) {
        self.displayName = displayName
    }
}
