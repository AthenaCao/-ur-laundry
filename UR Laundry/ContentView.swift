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
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [Profile]
    // Milestone 9: set only after the hardcoded credential pair is entered.
    @State private var isSignedIn = false
    @State private var store = LaundryStore()
    @State private var notificationsDenied = false

    var body: some View {
        Group {
            if !isSignedIn {
                SignInView(onSignIn: { isSignedIn = true })
            } else if currentDisplayName == nil {
                // Milestone 9: first launch captures a display name before the app opens.
                DisplayNameView(onSave: saveDisplayName)
            } else {
                NavigationStack {
                    BuildingSelectionView()
                }
                .safeAreaInset(edge: .top) {
                    VStack(spacing: 0) {
                        if store.connectionState != .connected {
                            ConnectionStatusBanner(state: store.connectionState)
                        }
                        if notificationsDenied {
                            NotificationsDisabledBanner()
                        }
                    }
                }
            }
        }
        .environment(store)
        .task {
            store.currentUserDisplayName = currentDisplayName
            store.connect()
            await LaundryNotifications.start()
            await refreshNotificationStatus()
        }
        .onChange(of: currentDisplayName) { _, newValue in
            store.currentUserDisplayName = newValue
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await refreshNotificationStatus() }
            } else if phase == .background {
                isSignedIn = false
            }
        }
    }

    private func refreshNotificationStatus() async {
        notificationsDenied = await LaundryNotifications.isDenied()
    }

    /// The saved display name, or nil if none has been set yet.
    private var currentDisplayName: String? {
        let name = profiles.first?.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return (name?.isEmpty == false) ? name : nil
    }

    /// Stores the display name in SwiftData (updates the existing Profile if any).
    private func saveDisplayName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let profile = profiles.first {
            profile.displayName = trimmed
        } else {
            modelContext.insert(Profile(displayName: trimmed))
        }
    }
}

/// Milestone 9: the one hardcoded credential pair that opens the app.
/// This is a demo gate, not security — the pair is visible in the source.
enum DemoCredentials {
    static let username = "urstudent"
    static let password = "meliora"

    /// Username ignores case and surrounding spaces; password must match exactly.
    static func matches(username enteredUsername: String, password enteredPassword: String) -> Bool {
        let cleaned = enteredUsername
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return cleaned == username && enteredPassword == password
    }
}

/// Milestone 9: first-launch screen that asks for the name other students see.
struct DisplayNameView: View {
    var onSave: (String) -> Void

    @State private var name = ""

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 24) {
            Text("What should we call you?")
                .font(.title2)
                .bold()
            Text("Other students see this name on machines you're using.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            TextField("Display name", text: $name)
                .textInputAutocapitalization(.words)
                .textFieldStyle(.roundedBorder)
            Button("Continue") { onSave(trimmedName) }
                .buttonStyle(.borderedProminent)
                .disabled(trimmedName.isEmpty)
        }
        .padding()
    }
}

/// Shows the live server connection status (step 8.6). Hidden while connected.
struct ConnectionStatusBanner: View {
    let state: ConnectionState

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: state == .offline ? "wifi.slash" : "arrow.triangle.2.circlepath")
            Text(state == .offline
                 ? "Offline — showing last known status"
                 : "Connecting to the laundry server…")
                .font(.subheadline)
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(10)
        .background(state == .offline ? Color.red : Color.gray)
    }
}

/// Shown when notification permission is denied: reminders/nudges won't appear.
struct NotificationsDisabledBanner: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 12) {
            LaundryIconView(icon: .notificationsOff, size: 22)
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

/// Sign-in screen (Milestone 9). Only the hardcoded pair in `DemoCredentials`
/// signs in; anything else shows an error and stays on this screen.
struct SignInView: View {
    var onSignIn: () -> Void

    @State private var username = ""
    @State private var password = ""
    @State private var showError = false

    private var canSignIn: Bool {
        !username.isEmpty && !password.isEmpty
    }

    var body: some View {
        VStack(spacing: 24) {
            LaundryIconView(icon: .logo, size: 96)
                .foregroundStyle(.tint)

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

            if showError {
                Text("Wrong username or password.")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            }

            Button("Sign In", action: attemptSignIn)
                .buttonStyle(.borderedProminent)
                .disabled(!canSignIn)

            #if DEBUG
            Button("Skip Sign In (Debug)") { onSignIn() }
                .font(.footnote)
                .foregroundStyle(.secondary)
            #endif
        }
        .padding()
        .onChange(of: username) { _, _ in showError = false }
        .onChange(of: password) { _, _ in showError = false }
    }

    /// Lets the user in only on the hardcoded pair; otherwise shows the error.
    private func attemptSignIn() {
        if DemoCredentials.matches(username: username, password: password) {
            onSignIn()
        } else {
            showError = true
        }
    }
}

/// Building list, populated from the store. One building at a time.
struct BuildingSelectionView: View {
    @Environment(LaundryStore.self) private var store
    @State private var showServerSettings = false

    var body: some View {
        List(store.buildings) { building in
            NavigationLink(building.name) {
                MachineOverviewView(buildingID: building.id)
            }
        }
        .navigationTitle("Select Building")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showServerSettings = true
                } label: {
                    Label("Server", systemImage: "gearshape")
                }
            }
        }
        .sheet(isPresented: $showServerSettings) {
            ServerSettingsView()
        }
    }
}

/// Lets the user point the app at a different server address (step 8.6) — e.g. a
/// Mac's LAN address from a physical device — and shows the connection status.
struct ServerSettingsView: View {
    @Environment(LaundryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var urlString = ServerSettings.baseURLString

    private var trimmedURL: String {
        urlString.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Server address") {
                    TextField("http://host:8000", text: $urlString)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section("Status") {
                    LabeledContent("Connection", value: store.connectionState.label)
                }
                Section {
                    Button("Reset to localhost") {
                        urlString = ServerSettings.defaultBaseURLString
                    }
                }
            }
            .navigationTitle("Laundry Server")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateServerURL(trimmedURL)
                        dismiss()
                    }
                    .disabled(trimmedURL.isEmpty)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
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
    @State private var showScanner = false
    /// Set by a successful scan; the Start Cycle sheet opens once the scanner closes.
    @State private var scannedMachine: Machine?
    @State private var scanErrorMessage = ""
    @State private var showScanError = false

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
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showScanner = true
                } label: {
                    Label("Scan", systemImage: "qrcode.viewfinder")
                }
            }
        }
        .sheet(isPresented: $showScanner, onDismiss: scannerDismissed) {
            QRScannerSheet(onScan: handleScan)
        }
        .alert("Can't claim that machine", isPresented: $showScanError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(scanErrorMessage)
        }
        .alert("Couldn't complete that", isPresented: Binding(
            get: { store.lastErrorMessage != nil },
            set: { if !$0 { store.lastErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.lastErrorMessage ?? "")
        }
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
            // allowsFullSwipe: false — a full/overshot swipe only reveals the
            // buttons; an action fires only when its button is tapped (avoids an
            // accidental trigger when a swipe runs off the screen edge).
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                // Owner confirms pickup of a finished machine (all builds).
                if machine.status == .finished {
                    Button {
                        Task { await store.markPickedUp(machineID: machine.id, buildingID: buildingID) }
                    } label: {
                        Label("Picked up", systemImage: "checkmark")
                    }
                    .tint(.blue)
                }
                // Nudge: only after a finished machine's grace period has elapsed.
                if store.isNudgeable(machine) {
                    Button {
                        Task { await store.nudge(machineID: machine.id, buildingID: buildingID) }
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

    /// A QR code was read: work out which machine it is, then close the scanner.
    /// The follow-up (Start Cycle sheet or error alert) runs in `scannerDismissed`,
    /// after the scanner sheet is fully gone.
    private func handleScan(_ text: String) {
        scannedMachine = nil
        scanErrorMessage = ""
        if let target = MachineQRCode.parse(text) {
            if let building, target.buildingName.lowercased() == building.name.lowercased() {
                let match = building.machines.first {
                    $0.kind == target.kind && $0.number == target.number
                }
                if let match {
                    if match.status == .free {
                        scannedMachine = match
                    } else {
                        scanErrorMessage = "\(match.kind.displayName) \(match.number) is not free right now."
                    }
                } else {
                    scanErrorMessage = "\(target.kind.displayName) \(target.number) isn't in this building's list."
                }
            } else {
                scanErrorMessage = "That code is for \(target.buildingName). Go back and pick that building first."
            }
        } else {
            scanErrorMessage = "That isn't a UR Laundry machine code."
        }
        showScanner = false
    }

    /// Runs when the scanner sheet has closed (after a scan or Cancel).
    private func scannerDismissed() {
        if let machine = scannedMachine {
            scannedMachine = nil
            startClaim(machine)
        } else if !scanErrorMessage.isEmpty {
            showScanError = true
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
        Task { await store.claim(machineID: id, buildingID: buildingID, by: name, minutes: minutesInput) }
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
            LaundryIconView(icon: machine.kind == .washer ? .washer : .dryer, size: 24)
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
