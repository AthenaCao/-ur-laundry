//
//  UR_LaundryApp.swift
//  UR Laundry
//
//  Created by Zhang, Yifei on 11/15/26.
//

import SwiftUI
import SwiftData

@main
struct UR_LaundryApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Profile.self)
    }
}
