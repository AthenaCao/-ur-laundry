//
//  ContentView.swift
//  UR Laundry
//
//  Created by Zhang, Yifei on 11/15/26.
//

import SwiftUI
import SwiftData
import UIKit

/// Root of the app shell. Milestone 1: placeholder navigation only.
/// Sign In → Building Selection → Machine Overview.
struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    // Placeholder gate. Real credential handling arrives in Milestone 9.
    @State private var isSignedIn = false
    @State private var store = LaundryStore()
    @State private var notificationsDenied = false

    var body: some View {
        Group {
            if isSignedIn {
                NavigationStack {
                    BuildingSelectionView()
                }
                .safeAreaInset(edge: .top) {
                    if notificationsDenied {
                        NotificationsDisabledBanner()
                    }
                }
            } else {
                SignInView(onSignIn: { isSignedIn = true })
            }
        }
        .environment(store)
        .task {
            await LaundryNotifications.start()
            await refreshNotificationStatus()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await refreshNotificationStatus() }
            }
        }
    }

    private func refreshNotificationStatus() async {
        notificationsDenied = await LaundryNotifications.isDenied()
    }
}

/// Shown when notification permission is denied: reminders/nudges won't appear.
struct NotificationsDisabledBanner: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "bell.slash.fill")
            VStack(alignment: .leading, spacing: 2) {
                Text("Notifications are off")
                    .font(.subheadline).bold()
                Text("You won't get laundry reminders or nudges.")
                    .font(.caption)
            }
            Spacer()
            Button("Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            .font(.subheadline.bold())
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(.orange)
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

/// Building list, populated from the store. One building at a time.
struct BuildingSelectionView: View {
    @Environment(LaundryStore.self) private var store

    var body: some View {
        List(store.buildings) { building in
            NavigationLink(building.name) {
                MachineOverviewView(buildingID: building.id)
            }
        }
        .navigationTitle("Select Building")
    }
}

/// Machine overview for one building, driven by the store so claims show live.
/// Washers and dryers are shown in separate sections as independent machines.
struct MachineOverviewView: View {
    @Environment(LaundryStore.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [Profile]
    let buildingID: UUID

    @State private var pendingClaimMachineID: UUID?
    @State private var showClaimSheet = false
    @State private var nameInput = ""
    @State private var minutesInput = 30

    private var building: Building? { store.building(id: buildingID) }
    private var washers: [Machine] {
        building?.machines.filter { $0.kind == .washer } ?? []
    }
    private var dryers: [Machine] {
        building?.machines.filter { $0.kind == .dryer } ?? []
    }

    /// The saved display name, or nil if none has been set yet.
    private var currentDisplayName: String? {
        let name = profiles.first?.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return (name?.isEmpty == false) ? name : nil
    }

    var body: some View {
        List {
            Section("Washers") {
                ForEach(washers) { machineRow($0) }
            }
            Section("Dryers") {
                ForEach(dryers) { machineRow($0) }
            }
        }
        .navigationTitle(building?.name ?? "Machines")
        .sheet(isPresented: $showClaimSheet) {
            ClaimSheetView(
                needsName: currentDisplayName == nil,
                name: $nameInput,
                minutes: $minutesInput,
                onStart: confirmClaim
            )
        }
    }

    @ViewBuilder
    private func machineRow(_ machine: Machine) -> some View {
        MachineRow(machine: machine)
            .swipeActions(edge: .trailing) {
                // Owner confirms pickup of a finished machine (all builds).
                if machine.status == .finished {
                    Button {
                        store.markPickedUp(machineID: machine.id, buildingID: buildingID)
                    } label: {
                        Label("Picked up", systemImage: "checkmark")
                    }
                    .tint(.blue)
                }
                // Nudge: only after a finished machine's grace period has elapsed.
                if store.isNudgeable(machine) {
                    Button {
                        store.nudge(machineID: machine.id, buildingID: buildingID)
                    } label: {
                        Label("Nudge", systemImage: "bell.badge")
                    }
                    .tint(.orange)
                }
                #if DEBUG
                // Simulate-scan claim (DEBUG only): swipe a free machine to claim it.
                if machine.status == .free {
                    Button {
                        startClaim(machine)
                    } label: {
                        Label("Claim", systemImage: "qrcode.viewfinder")
                    }
                    .tint(.green)
                }
                #endif
            }
    }

    /// Opens the Start Cycle sheet to collect a duration (and a name if needed).
    private func startClaim(_ machine: Machine) {
        pendingClaimMachineID = machine.id
        nameInput = currentDisplayName ?? ""
        minutesInput = 30
        showClaimSheet = true
    }

    /// Saves the display name (if new), then claims the pending machine for the
    /// chosen number of minutes.
    private func confirmClaim() {
        let name = currentDisplayName ?? nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, minutesInput > 0, let id = pendingClaimMachineID else { return }
        if currentDisplayName == nil {
            if let profile = profiles.first {
                profile.displayName = name
            } else {
                modelContext.insert(Profile(displayName: name))
            }
        }
        store.claim(machineID: id, buildingID: buildingID, by: name, minutes: minutesInput)
        pendingClaimMachineID = nil
        showClaimSheet = false
    }
}

/// Collects a cycle duration (and the display name on first use) before claiming.
/// Minutes are chosen digit-by-digit on separate wheels (odometer style).
struct ClaimSheetView: View {
    let needsName: Bool
    @Binding var name: String
    @Binding var minutes: Int
    var onStart: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var hundreds = 0
    @State private var tens = 0
    @State private var ones = 0

    private var composedMinutes: Int { hundreds * 100 + tens * 10 + ones }

    private var canStart: Bool {
        let nameOK = !needsName || !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return nameOK && composedMinutes > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                if needsName {
                    Section("Your display name") {
                        TextField("e.g. Athena", text: $name)
                            .textInputAutocapitalization(.words)
                    }
                }
                Section("Cycle length (minutes)") {
                    HStack(spacing: 4) {
                        digitWheel($hundreds, range: 0...1)
                        digitWheel($tens, range: 0...9)
                        digitWheel($ones, range: 0...9)
                        Text("min")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Start Cycle")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        minutes = composedMinutes
                        onStart()
                    }
                    .disabled(!canStart)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                let m = max(0, minutes)
                hundreds = (m / 100) % 10
                tens = (m / 10) % 10
                ones = m % 10
            }
        }
    }

    /// A single-digit wheel for one place value.
    private func digitWheel(_ selection: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Picker("", selection: selection) {
            ForEach(range, id: \.self) { digit in
                Text("\(digit)").tag(digit)
            }
        }
        .pickerStyle(.wheel)
        .labelsHidden()
        .frame(width: 44)
        .clipped()
    }
}

/// A single machine row: icon, label, and color-coded status.
/// For in-use machines it shows the remaining time from the model (static sample
/// data for now; the live countdown arrives in Milestone 6).
struct MachineRow: View {
    let machine: Machine

    var body: some View {
        HStack {
            Image(systemName: machine.kind == .washer ? "washer" : "dryer")
                .foregroundStyle(.tint)
            Text("\(machine.kind.displayName) \(machine.number)")
            Spacer()
            status
        }
    }

    @ViewBuilder
    private var status: some View {
        switch machine.status {
        case .free:
            Text("Free")
                .foregroundStyle(.green)
        case .inUse:
            VStack(alignment: .trailing, spacing: 2) {
                Text("In Use")
                    .foregroundStyle(.orange)
                if let name = machine.occupantDisplayName {
                    Text("by \(name)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let seconds = machine.remainingSeconds {
                    Text(Self.timeRemaining(seconds))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        case .finished:
            VStack(alignment: .trailing, spacing: 2) {
                Text("Finished — awaiting pickup")
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.trailing)
                if let name = machine.occupantDisplayName {
                    Text("by \(name)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Formats remaining seconds as "M:SS left".
    private static func timeRemaining(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d left", minutes, secs)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Profile.self, inMemory: true)
}
