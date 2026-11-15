//
//  ContentView.swift
//  UR Laundry
//
//  Created by Zhang, Yifei on 11/15/26.
//

import SwiftUI

/// Root of the app shell. Milestone 1: placeholder navigation only.
/// Sign In → Building Selection → Machine Overview.
struct ContentView: View {
    // Placeholder gate. Real credential handling arrives in Milestone 9.
    @State private var isSignedIn = false

    var body: some View {
        if isSignedIn {
            NavigationStack {
                BuildingSelectionView()
            }
        } else {
            SignInView(onSignIn: { isSignedIn = true })
        }
    }
}

/// Placeholder sign-in screen. Real username/password gate arrives in Milestone 9.
struct SignInView: View {
    var onSignIn: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("UR Laundry")
                .font(.largeTitle)
                .bold()
            Text("Sign In")
                .font(.title2)
                .foregroundStyle(.secondary)
            Button("Sign In", action: onSignIn)
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

/// Placeholder building list. Real buildings / sample data arrive in Milestones 2–3.
struct BuildingSelectionView: View {
    private let placeholderBuildings = ["Wilder", "Crosby", "Riverview", "Anderson"]

    var body: some View {
        List(placeholderBuildings, id: \.self) { building in
            NavigationLink(building) {
                MachineOverviewView(buildingName: building)
            }
        }
        .navigationTitle("Select Building")
    }
}

/// Placeholder machine overview. Real machine list / status arrives in Milestone 4.
struct MachineOverviewView: View {
    let buildingName: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "washer")
                .font(.largeTitle)
                .foregroundStyle(.tint)
            Text("Machines in \(buildingName)")
                .font(.headline)
            Text("Placeholder — machine list arrives in Milestone 4.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
        .navigationTitle(buildingName)
    }
}

#Preview {
    ContentView()
}
