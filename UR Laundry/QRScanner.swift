//
//  QRScanner.swift
//  UR Laundry
//
//  Real camera QR scanning for claiming a machine.
//  - MachineQRCode: the text stored in each machine's QR code, and how to read it.
//  - QRScannerSheet: the Scan screen (asks for camera access, explains itself
//    when the camera can't be used, e.g. in the simulator).
//  - QRCameraView: the live camera, wrapping VisionKit's DataScannerViewController.
//
//  Needs a physical iPhone and the "Privacy - Camera Usage Description" Info key
//  (a manual Xcode step). See docs/SCANNING.md.
//

import SwiftUI
import AVFoundation
import Vision
import VisionKit

/// The text inside a machine's QR code: `urlaundry:<building>:<washer|dryer>:<number>`,
/// e.g. `urlaundry:Burton:washer:1`. Text (not the machine's UUID) because sample
/// machines get a new UUID on every launch.
enum MachineQRCode {
    static let prefix = "urlaundry"

    struct Target: Equatable {
        var buildingName: String
        var kind: MachineKind
        var number: Int
    }

    /// The text to encode in the QR code for a machine.
    static func payload(buildingName: String, kind: MachineKind, number: Int) -> String {
        "\(prefix):\(buildingName):\(kind.rawValue):\(number)"
    }

    /// Reads a scanned string; nil if it is not a UR Laundry machine code.
    static func parse(_ text: String) -> Target? {
        let parts = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: ":")
        guard parts.count == 4,
              parts[0].lowercased() == prefix,
              !parts[1].isEmpty,
              let kind = MachineKind(rawValue: parts[2].lowercased()),
              let number = Int(parts[3])
        else { return nil }
        return Target(buildingName: parts[1], kind: kind, number: number)
    }
}

/// The Scan screen. Calls `onScan` once with the first QR code's text.
struct QRScannerSheet: View {
    var onScan: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase = .checking
    @State private var didScan = false

    enum Phase {
        case checking
        case ready
        case unsupported
        case missingUsageDescription
        case denied
    }

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .checking:
                    ProgressView()
                case .ready:
                    QRCameraView(onScan: deliver)
                        .ignoresSafeArea(edges: .bottom)
                case .unsupported:
                    ContentUnavailableView(
                        "No camera here",
                        systemImage: "qrcode.viewfinder",
                        description: Text("Scanning needs a real iPhone. In the simulator, swipe a free machine and tap Claim instead.")
                    )
                case .missingUsageDescription:
                    ContentUnavailableView(
                        "Camera not set up",
                        systemImage: "qrcode.viewfinder",
                        description: Text("The project is missing the \"Privacy - Camera Usage Description\" Info key. See docs/SCANNING.md.")
                    )
                case .denied:
                    ContentUnavailableView(
                        "Camera access is off",
                        systemImage: "qrcode.viewfinder",
                        description: Text("Allow camera access for UR Laundry in Settings to scan a machine.")
                    )
                }
            }
            .navigationTitle("Scan Machine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task { await prepare() }
        }
    }

    /// Works out whether the camera can be used, asking for permission if needed.
    private func prepare() async {
        guard DataScannerViewController.isSupported else {
            phase = .unsupported
            return
        }
        // Asking for the camera without this Info key crashes the app, so check first.
        guard Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil else {
            phase = .missingUsageDescription
            return
        }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        phase = granted ? .ready : .denied
    }

    /// Forwards only the first scan.
    private func deliver(_ text: String) {
        guard !didScan else { return }
        didScan = true
        onScan(text)
    }
}

/// Live camera that reports QR code text.
struct QRCameraView: UIViewControllerRepresentable {
    var onScan: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan)
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning {
            try? scanner.startScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onScan: (String) -> Void

        init(onScan: @escaping (String) -> Void) {
            self.onScan = onScan
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let text = barcode.payloadStringValue {
                    onScan(text)
                    return
                }
            }
        }
    }
}
