# QR Scanning — Setup & Usage

The QR scanning code (`QRScanner.swift`) is built and works on a physical iPhone.
To enable it you need to add one Info.plist key in Xcode. Without it the scanner
sheet shows "Camera not set up" instead of crashing.

## QR code format

Each machine's QR code encodes a plain text string:

```
urlaundry:<BuildingName>:<kind>:<number>
```

Examples:
- `urlaundry:Burton:washer:1`
- `urlaundry:Burton:dryer:3`
- `urlaundry:Crosby:washer:2`

- **BuildingName** must match the building's name in `SampleData.buildingNames`
  (case-insensitive comparison in `handleScan`).
- **kind** is `washer` or `dryer` (lowercase).
- **number** is the integer machine number (1-based).

Test QR codes for Burton (4 washers + 4 dryers) are in
`docs/UR_Laundry_test_QR_codes_Burton.pdf`.

## Enabling the camera on a physical device

The scanner is fully built; it only needs the camera privacy key:

1. In Xcode, select the **UR Laundry** target.
2. Open the **Info** tab.
3. Click **+** to add a new key.
4. Choose **Privacy - Camera Usage Description**
   (key: `NSCameraUsageDescription`).
5. Set the value to something like:
   `"UR Laundry needs camera access to scan machine QR codes."`
6. Build and run on a physical iPhone.

> **Why manual:** `AGENTS.md` requires that Info.plist / entitlement changes are
> named and left for the developer — the assistant never edits them silently.

## Simulator behavior

`DataScannerViewController.isSupported` returns `false` on the simulator. The
scanner sheet shows a helpful `ContentUnavailableView`:

> "Scanning needs a real iPhone. In the simulator, swipe a free machine and tap
> Claim instead."

The DEBUG simulate-scan swipe action remains available in the simulator as the
testing path.

## Permission states

| State | What the user sees |
|-------|--------------------|
| `NSCameraUsageDescription` missing | "Camera not set up" with a note to see this doc |
| Simulator (unsupported) | "No camera here" with simulate-scan hint |
| Camera denied | "Camera access is off" with a Settings link |
| Camera granted | Live camera viewfinder with QR highlighting |

## How scanning feeds into a claim

1. User taps **Scan** in the Machine Overview toolbar.
2. `QRScannerSheet` opens; camera starts.
3. First valid barcode payload is passed to `MachineOverviewView.handleScan(_:)`.
4. `MachineQRCode.parse(_:)` checks the payload format.
5. If the building matches and the machine is free, `scannedMachine` is set and the
   scanner sheet closes.
6. `scannerDismissed()` fires; calls `startClaim(_:)` → opens the Start Cycle sheet.
7. If anything is wrong (wrong building, machine not free, unrecognized code) an
   alert fires instead.
