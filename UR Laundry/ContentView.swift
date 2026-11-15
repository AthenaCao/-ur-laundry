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

/// Sign-in screen. Fields are present now; the hardcoded correct-credential
/// check and wrong-credential error arrive in Milestone 9. For now, any
/// non-empty username/password proceeds.
struct SignInView: View {
    var onSignIn: () -> Void

    @State private var username = ""
    @State private var password = ""

    private var canSignIn: Bool {
        !username.isEmpty && !password.isEmpty
    }

    var body: some View {
        VStack(spacing: 24) {
            Text("UR Laundry")
                .font(.largeTitle)
                .bold()

            VStack(spacing: 12) {
                TextField("Username", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Password", text: $password)
                    .textContentType(.password)
            }
            .textFieldStyle(.roundedBorder)

            Button("Sign In", action: onSignIn)
                .buttonStyle(.borderedProminent)
                .disabled(!canSignIn)
        }
        .padding()
    }
}

/// Building list, populated from sample data. One building at a time.
struct BuildingSelectionView: View {
    private let buildings = SampleData.buildings

    var body: some View {
        List(buildings) { building in
            NavigationLink(building.name) {
                MachineOverviewView(building: building)
            }
        }
        .navigationTitle("Select Building")
    }
}

/// Machine overview for one building, populated from sample data.
/// Richer status/time-remaining presentation arrives in Milestone 4.
struct MachineOverviewView: View {
    let building: Building

    var body: some View {
        List(building.machines) { machine in
            HStack {
                Text("\(machine.kind.displayName) \(machine.number)")
                Spacer()
                Text(machine.status.displayName)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(building.name)
    }
}

#Preview {
    ContentView()
}
